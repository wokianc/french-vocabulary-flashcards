import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/learning/application/learning_session_controller.dart';

void main() {
  group('M12 learning session controller', () {
    test('builds a stable regular queue for the selected group', () {
      final queue = buildLearningQueue(
        snapshot: _snapshot(),
        userId: 'user-1',
        groupId: 'daily',
      );

      expect(queue.map((item) => item.card.cardKey), <String>[
        'pain_fr',
        'chat_fr',
      ]);
      expect(queue.map((item) => item.familiarity), <int>[1, 3]);
    });

    test(
      'commits familiarity 10 once and keeps buttons locked during advance',
      () async {
        final committer = _RecordingCommitter();
        final controller = LearningSessionController(
          groupRepository: _FakeGroupRepository(_snapshot()),
          committer: committer,
          userId: 'user-1',
          groupId: 'daily',
          transitionDuration: const Duration(milliseconds: 1),
          now: () => DateTime.utc(2026, 5, 13, 10),
        );
        addTearDown(controller.dispose);

        await controller.load();
        final initial = controller.state as LearningSessionLoaded;
        expect(initial.currentCard?.card.cardKey, 'pain_fr');

        await controller.selectFamiliarity(10);
        await controller.selectFamiliarity(7);

        expect(committer.commits, hasLength(1));
        expect(committer.commits.single.cardKey, 'pain_fr');
        expect(committer.commits.single.familiarity, 10);
        expect(
          committer.commits.single.lastStudiedAt,
          DateTime.utc(2026, 5, 13, 10),
        );

        final advanced = controller.state as LearningSessionLoaded;
        expect(advanced.isTransitioning, isTrue);
        expect(advanced.outgoingCard?.card.cardKey, 'pain_fr');
        expect(advanced.currentCard?.card.cardKey, 'chat_fr');

        await Future<void>.delayed(const Duration(milliseconds: 5));
        final settled = controller.state as LearningSessionLoaded;
        expect(settled.isTransitioning, isFalse);
        expect(settled.outgoingCard, isNull);
      },
    );
  });

  group('M13 previous card recovery', () {
    test('recovers previous card once and returns after corrected score',
        () async {
      final committer = _RecordingCommitter();
      final controller = LearningSessionController(
        groupRepository: _FakeGroupRepository(_recoverySnapshot()),
        committer: committer,
        userId: 'user-1',
        groupId: 'daily',
        transitionDuration: const Duration(milliseconds: 1),
      );
      addTearDown(controller.dispose);

      await controller.load();
      expect(
        (controller.state as LearningSessionLoaded).currentCard?.card.cardKey,
        'chat_fr',
      );
      expect(
        (controller.state as LearningSessionLoaded).canRecoverPrevious,
        isFalse,
      );

      await controller.selectFamiliarity(2);
      await Future<void>.delayed(const Duration(milliseconds: 5));

      var state = controller.state as LearningSessionLoaded;
      expect(state.currentCard?.card.cardKey, 'pain_fr');
      expect(state.previousCard?.card.cardKey, 'chat_fr');
      expect(state.canRecoverPrevious, isTrue);
      expect(_familiarityFor(state, 'chat_fr'), 2);

      expect(controller.recoverPreviousCard(), isTrue);
      state = controller.state as LearningSessionLoaded;
      expect(state.currentCard?.card.cardKey, 'chat_fr');
      expect(state.isRecoveringPrevious, isTrue);
      expect(state.canRecoverPrevious, isFalse);
      expect(controller.recoverPreviousCard(), isFalse);

      await controller.selectFamiliarity(8);
      state = controller.state as LearningSessionLoaded;
      expect(state.currentCard?.card.cardKey, 'pain_fr');
      expect(state.canRecoverPrevious, isFalse);
      expect(_familiarityFor(state, 'chat_fr'), 8);
      expect(state.lastScore?.cardKey, 'chat_fr');
      expect(state.lastScore?.familiarity, 8);
      expect(committer.commits.map((commit) => commit.familiarity), <int>[
        2,
        8,
      ]);
    });

    test('keeps only one previous card in memory', () async {
      final controller = LearningSessionController(
        groupRepository: _FakeGroupRepository(_recoverySnapshot()),
        committer: _RecordingCommitter(),
        userId: 'user-1',
        groupId: 'daily',
        transitionDuration: const Duration(milliseconds: 1),
      );
      addTearDown(controller.dispose);

      await controller.load();
      await controller.selectFamiliarity(3);
      await Future<void>.delayed(const Duration(milliseconds: 5));

      var state = controller.state as LearningSessionLoaded;
      expect(state.currentCard?.card.cardKey, 'pain_fr');
      expect(state.previousCard?.card.cardKey, 'chat_fr');

      await controller.selectFamiliarity(4);
      await Future<void>.delayed(const Duration(milliseconds: 5));

      state = controller.state as LearningSessionLoaded;
      expect(state.currentCard?.card.cardKey, 'livre_fr');
      expect(state.previousCard?.card.cardKey, 'pain_fr');

      expect(controller.recoverPreviousCard(), isTrue);
      state = controller.state as LearningSessionLoaded;
      expect(state.currentCard?.card.cardKey, 'pain_fr');
    });
  });
}

GroupRepositorySnapshot _snapshot() {
  final now = DateTime.utc(2026, 5, 13);
  return GroupRepositorySnapshot(
    library: models.Library(
      id: 'library',
      version: 'test',
      name: 'French Nouns',
      createdAt: now,
      updatedAt: now,
    ),
    groups: <models.VocabularyGroup>[
      models.VocabularyGroup(
        id: 'daily',
        libraryId: 'library',
        name: 'Daily',
        sortOrder: 1,
      ),
    ],
    cards: <models.Card>[
      _card('chat_fr', 'chat'),
      _card('pain_fr', 'pain'),
      _card('livre_fr', 'livre'),
      _card('ami_fr', 'ami'),
      _card('table_fr', 'table'),
      _card('archive_fr', 'archive', archived: true),
    ],
    memberships: const <models.CardGroupMembership>[
      models.CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'pain_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'livre_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'ami_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'table_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'archive_fr'),
    ],
    userCardStates: <models.UserCardState>[
      _state('chat_fr', 3, now),
      _state('pain_fr', 1, now),
      _state('livre_fr', 10, now),
      _state('ami_fr', 4, now, isDeletedGlobal: true),
      _state('table_fr', 2, now),
    ],
    userGroupRemovals: <models.UserGroupRemoval>[
      models.UserGroupRemoval(
        userId: 'user-1',
        groupId: 'daily',
        cardKey: 'table_fr',
        isRemoved: true,
        updatedAt: now,
      ),
    ],
    pendingSyncGroupIds: const <String>{},
    syncStatusText: 'Connected',
  );
}

GroupRepositorySnapshot _recoverySnapshot() {
  final now = DateTime.utc(2026, 5, 13);
  return GroupRepositorySnapshot(
    library: models.Library(
      id: 'library',
      version: 'test',
      name: 'French Nouns',
      createdAt: now,
      updatedAt: now,
    ),
    groups: <models.VocabularyGroup>[
      models.VocabularyGroup(
        id: 'daily',
        libraryId: 'library',
        name: 'Daily',
        sortOrder: 1,
      ),
    ],
    cards: <models.Card>[
      _card('chat_fr', 'chat'),
      _card('pain_fr', 'pain'),
      _card('livre_fr', 'livre'),
    ],
    memberships: const <models.CardGroupMembership>[
      models.CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'pain_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'livre_fr'),
    ],
    userCardStates: <models.UserCardState>[
      _state('chat_fr', 1, now),
      _state('pain_fr', 2, now),
      _state('livre_fr', 3, now),
    ],
    userGroupRemovals: const <models.UserGroupRemoval>[],
    pendingSyncGroupIds: const <String>{},
    syncStatusText: 'Connected',
  );
}

models.Card _card(String cardKey, String word, {bool archived = false}) {
  return models.Card(
    cardKey: cardKey,
    libraryId: 'library',
    wordType: models.WordTypes.noun,
    frenchWord: word,
    initialFamiliarity: 0,
    archived: archived,
  );
}

models.UserCardState _state(
  String cardKey,
  int familiarity,
  DateTime now, {
  bool isDeletedGlobal = false,
}) {
  return models.UserCardState(
    userId: 'user-1',
    cardKey: cardKey,
    familiarity: familiarity,
    isDeletedGlobal: isDeletedGlobal,
    updatedAt: now,
  );
}

final class _FakeGroupRepository implements GroupRepository {
  const _FakeGroupRepository(this.snapshot);

  final GroupRepositorySnapshot snapshot;

  @override
  Future<GroupRepositorySnapshot> loadSnapshot(String userId) async => snapshot;
}

final class _RecordingCommitter implements LearningCardStateCommitter {
  final List<LearningFamiliarityCommit> commits = <LearningFamiliarityCommit>[];

  @override
  Future<void> commitFamiliarity(LearningFamiliarityCommit commit) async {
    commits.add(commit);
  }
}

int _familiarityFor(LearningSessionLoaded state, String cardKey) {
  return state.queue
      .singleWhere((item) => item.card.cardKey == cardKey)
      .familiarity;
}
