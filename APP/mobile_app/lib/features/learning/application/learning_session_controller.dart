import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/user_state_repository.dart';
import 'package:french_vocab_mobile/features/sync/application/learning_state_draft_buffer.dart';

abstract interface class LearningCardStateCommitter {
  Future<void> commitFamiliarity(LearningFamiliarityCommit commit);
}

@immutable
final class LearningFamiliarityCommit {
  const LearningFamiliarityCommit({
    required this.userId,
    required this.groupId,
    required this.cardKey,
    required this.familiarity,
    required this.visibilityStates,
    required this.currentImageIndex,
    required this.lastStudiedAt,
    required this.updatedAt,
  });

  final String userId;
  final String groupId;
  final String cardKey;
  final int familiarity;
  final Map<String, bool> visibilityStates;
  final int? currentImageIndex;
  final DateTime lastStudiedAt;
  final DateTime updatedAt;
}

final class UserStateLearningCardStateCommitter
    implements LearningCardStateCommitter {
  const UserStateLearningCardStateCommitter({
    required UserStateRepository userStateRepository,
  }) : _userStateRepository = userStateRepository;

  final UserStateRepository _userStateRepository;

  @override
  Future<void> commitFamiliarity(LearningFamiliarityCommit commit) async {
    final draft = LearningCardStateDraft(
      userStateRepository: _userStateRepository,
    );
    for (final entry in commit.visibilityStates.entries) {
      draft.setVisibility(entry.key, entry.value);
    }
    final currentImageIndex = commit.currentImageIndex;
    if (currentImageIndex != null) {
      draft.setCurrentImageIndex(currentImageIndex);
    }
    await draft.commitWithFamiliarity(
      userId: commit.userId,
      cardKey: commit.cardKey,
      familiarity: commit.familiarity,
      lastStudiedAt: commit.lastStudiedAt,
      updatedAt: commit.updatedAt,
    );
  }
}

final class InMemoryLearningCardStateCommitter
    implements LearningCardStateCommitter {
  final List<LearningFamiliarityCommit> commits = <LearningFamiliarityCommit>[];

  @override
  Future<void> commitFamiliarity(LearningFamiliarityCommit commit) async {
    commits.add(commit);
  }
}

@immutable
final class LearningSessionCardScore {
  const LearningSessionCardScore({
    required this.cardKey,
    required this.familiarity,
  });

  final String cardKey;
  final int familiarity;
}

@immutable
final class LearningQueueCard {
  const LearningQueueCard({required this.card, required this.familiarity});

  final models.Card card;
  final int familiarity;

  LearningQueueCard copyWith({int? familiarity}) {
    return LearningQueueCard(
      card: card,
      familiarity: familiarity ?? this.familiarity,
    );
  }
}

sealed class LearningSessionState {
  const LearningSessionState();
}

final class LearningSessionLoading extends LearningSessionState {
  const LearningSessionLoading();
}

final class LearningSessionEmpty extends LearningSessionState {
  const LearningSessionEmpty();
}

final class LearningSessionFailure extends LearningSessionState {
  const LearningSessionFailure(this.message);

  final String message;
}

final class LearningSessionLoaded extends LearningSessionState {
  const LearningSessionLoaded({
    required this.queue,
    required this.currentIndex,
    required this.isTransitioning,
    required this.isRecoveringPrevious,
    this.previousIndex,
    this.returnIndexAfterRecovery,
    this.lastScore,
    this.outgoingCard,
  });

  final List<LearningQueueCard> queue;
  final int currentIndex;
  final bool isTransitioning;
  final int? previousIndex;
  final int? returnIndexAfterRecovery;
  final bool isRecoveringPrevious;
  final LearningSessionCardScore? lastScore;
  final LearningQueueCard? outgoingCard;

  LearningQueueCard? get currentCard {
    if (currentIndex < 0 || currentIndex >= queue.length) {
      return null;
    }
    return queue[currentIndex];
  }

  LearningQueueCard? get previousCard {
    final index = previousIndex;
    if (index == null || index < 0 || index >= queue.length) {
      return null;
    }
    return queue[index];
  }

  bool get canRecoverPrevious =>
      previousCard != null &&
      currentCard != null &&
      !isRecoveringPrevious &&
      !isTransitioning;

  bool get isComplete => currentCard == null && outgoingCard == null;
}

class LearningSessionController extends ChangeNotifier {
  LearningSessionController({
    required GroupRepository groupRepository,
    required LearningCardStateCommitter committer,
    required String userId,
    required String groupId,
    Duration transitionDuration = const Duration(milliseconds: 320),
    DateTime Function()? now,
  })  : _groupRepository = groupRepository,
        _committer = committer,
        _userId = userId,
        _groupId = groupId,
        _transitionDuration = transitionDuration,
        _now = now ?? DateTime.now;

  final GroupRepository _groupRepository;
  final LearningCardStateCommitter _committer;
  final String _userId;
  final String _groupId;
  final Duration _transitionDuration;
  final DateTime Function() _now;

  LearningSessionState _state = const LearningSessionLoading();
  List<LearningQueueCard> _queue = const <LearningQueueCard>[];
  int _currentIndex = 0;
  int? _previousIndex;
  int? _returnIndexAfterRecovery;
  bool _isRecoveringPrevious = false;
  bool _isTransitioning = false;
  LearningQueueCard? _outgoingCard;
  LearningSessionCardScore? _lastScore;
  Timer? _transitionTimer;
  final Map<String, bool> _visibilityStates = <String, bool>{};
  int? _currentImageIndex;
  bool _disposed = false;

  LearningSessionState get state => _state;

  Future<void> load() async {
    _setState(const LearningSessionLoading());
    try {
      final snapshot = await _groupRepository.loadSnapshot(_userId);
      if (_disposed) {
        return;
      }
      _queue = buildLearningQueue(
        snapshot: snapshot,
        userId: _userId,
        groupId: _groupId,
      );
      _currentIndex = 0;
      _previousIndex = null;
      _returnIndexAfterRecovery = null;
      _isRecoveringPrevious = false;
      _isTransitioning = false;
      _outgoingCard = null;
      _lastScore = null;
      _emitCurrentState();
    } on Object catch (error) {
      if (!_disposed) {
        _setState(LearningSessionFailure(error.toString()));
      }
    }
  }

  void setVisibility(String elementKey, bool isVisible) {
    _visibilityStates[models.ElementKeys.requireAccepted(elementKey)] =
        isVisible;
  }

  void setCurrentImageIndex(int currentImageIndex) {
    if (currentImageIndex < 1 || currentImageIndex > 4) {
      throw RangeError.range(currentImageIndex, 1, 4, 'currentImageIndex');
    }
    _currentImageIndex = currentImageIndex;
  }

  bool recoverPreviousCard() {
    final currentState = _state;
    if (currentState is! LearningSessionLoaded ||
        !currentState.canRecoverPrevious) {
      return false;
    }

    _transitionTimer?.cancel();
    _outgoingCard = null;
    _isTransitioning = false;
    _returnIndexAfterRecovery = _currentIndex;
    _currentIndex = _previousIndex!;
    _isRecoveringPrevious = true;
    _emitCurrentState();
    return true;
  }

  Future<void> selectFamiliarity(int familiarity) async {
    RangeError.checkValueInInterval(familiarity, 1, 10, 'familiarity');
    final currentState = _state;
    if (currentState is! LearningSessionLoaded ||
        currentState.isTransitioning ||
        currentState.currentCard == null) {
      return;
    }

    final currentCard = currentState.currentCard!;
    _isTransitioning = true;
    _emitCurrentState();

    final timestamp = _now().toUtc();
    try {
      await _committer.commitFamiliarity(
        LearningFamiliarityCommit(
          userId: _userId,
          groupId: _groupId,
          cardKey: currentCard.card.cardKey,
          familiarity: familiarity,
          visibilityStates: Map<String, bool>.unmodifiable(_visibilityStates),
          currentImageIndex: _currentImageIndex,
          lastStudiedAt: timestamp,
          updatedAt: timestamp,
        ),
      );
    } on Object catch (error) {
      if (!_disposed) {
        _isTransitioning = false;
        _setState(LearningSessionFailure(error.toString()));
      }
      return;
    }

    if (_disposed) {
      return;
    }

    _queue = <LearningQueueCard>[
      for (final item in _queue)
        if (item.card.cardKey == currentCard.card.cardKey)
          item.copyWith(familiarity: familiarity)
        else
          item,
    ];
    _visibilityStates.clear();
    _currentImageIndex = null;
    _lastScore = LearningSessionCardScore(
      cardKey: currentCard.card.cardKey,
      familiarity: familiarity,
    );
    _outgoingCard = currentCard;

    if (_isRecoveringPrevious) {
      _currentIndex = _returnIndexAfterRecovery ?? _currentIndex;
      _previousIndex = null;
      _returnIndexAfterRecovery = null;
      _isRecoveringPrevious = false;
    } else {
      final nextIndex = _currentIndex + 1;
      if (nextIndex >= _queue.length) {
        _currentIndex = nextIndex;
        _previousIndex = null;
      } else {
        _previousIndex = _currentIndex;
        _currentIndex = nextIndex;
      }
    }
    _emitCurrentState();

    _transitionTimer?.cancel();
    _transitionTimer = Timer(_transitionDuration, () {
      if (_disposed) {
        return;
      }
      _outgoingCard = null;
      _isTransitioning = false;
      _emitCurrentState();
    });
  }

  void _emitCurrentState() {
    if (_queue.isEmpty) {
      _setState(const LearningSessionEmpty());
      return;
    }
    _setState(
      LearningSessionLoaded(
        queue: List<LearningQueueCard>.unmodifiable(_queue),
        currentIndex: _currentIndex,
        isTransitioning: _isTransitioning,
        previousIndex: _previousIndex,
        returnIndexAfterRecovery: _returnIndexAfterRecovery,
        isRecoveringPrevious: _isRecoveringPrevious,
        lastScore: _lastScore,
        outgoingCard: _outgoingCard,
      ),
    );
  }

  void _setState(LearningSessionState state) {
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _transitionTimer?.cancel();
    super.dispose();
  }
}

List<LearningQueueCard> buildLearningQueue({
  required GroupRepositorySnapshot snapshot,
  required String userId,
  required String groupId,
}) {
  final memberCardKeys = snapshot.memberships
      .where((membership) => membership.groupId == groupId)
      .map((membership) => models.requireFrenchCardKey(membership.cardKey))
      .toSet();
  final removedCardKeys = snapshot.userGroupRemovals
      .where(
        (removal) =>
            removal.userId == userId &&
            removal.groupId == groupId &&
            removal.isRemoved,
      )
      .map((removal) => removal.cardKey)
      .toSet();
  final statesByCardKey = <String, models.UserCardState>{
    for (final state in snapshot.userCardStates)
      if (state.userId == userId) state.cardKey: state,
  };

  final queue = <LearningQueueCard>[];
  for (final card in snapshot.cards) {
    models.requireFrenchCardKey(card.cardKey);
    if (!memberCardKeys.contains(card.cardKey) ||
        card.archived ||
        !card.isSupportedWordType ||
        removedCardKeys.contains(card.cardKey)) {
      continue;
    }

    final userState = statesByCardKey[card.cardKey];
    if (userState?.isDeletedGlobal ?? false) {
      continue;
    }
    final familiarity = userState?.familiarity ?? card.initialFamiliarity;
    if (familiarity >= 10) {
      continue;
    }
    queue.add(LearningQueueCard(card: card, familiarity: familiarity));
  }

  queue.sort((left, right) {
    final familiarityCompare = left.familiarity.compareTo(right.familiarity);
    if (familiarityCompare != 0) {
      return familiarityCompare;
    }
    final wordCompare = left.card.frenchWord.toLowerCase().compareTo(
          right.card.frenchWord.toLowerCase(),
        );
    if (wordCompare != 0) {
      return wordCompare;
    }
    return left.card.cardKey.compareTo(right.card.cardKey);
  });
  return List<LearningQueueCard>.unmodifiable(queue);
}
