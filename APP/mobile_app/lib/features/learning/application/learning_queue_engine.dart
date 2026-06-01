import 'package:french_vocab_mobile/data/models/models.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/learning/domain/learning_queue.dart';

export 'package:french_vocab_mobile/features/learning/domain/learning_queue.dart';

final class LearningQueueEngine {
  const LearningQueueEngine();

  LearningQueueRound buildRound({
    required String userId,
    required String groupId,
    required GroupRepositorySnapshot snapshot,
  }) {
    if (snapshot.library == null) {
      return LearningQueueRound.empty(groupId: groupId);
    }

    final cardsByKey = <String, Card>{
      for (final card in snapshot.cards) card.cardKey: card,
    };
    final statesByKey = <String, UserCardState>{
      for (final state in snapshot.userCardStates)
        if (state.userId == userId) state.cardKey: state,
    };
    final removedCardKeys = <String>{
      for (final removal in snapshot.userGroupRemovals)
        if (removal.userId == userId &&
            removal.groupId == groupId &&
            removal.isRemoved)
          removal.cardKey,
    };

    final seenCardKeys = <String>{};
    final items = <LearningQueueItem>[];
    for (final membership in snapshot.memberships) {
      if (membership.groupId != groupId ||
          !seenCardKeys.add(membership.cardKey)) {
        continue;
      }

      final card = cardsByKey[membership.cardKey];
      if (card == null || card.archived || !card.isSupportedWordType) {
        continue;
      }

      final state = statesByKey[card.cardKey];
      if (state?.isDeletedGlobal ?? false) {
        continue;
      }
      if (removedCardKeys.contains(card.cardKey)) {
        continue;
      }

      final familiarity = state?.familiarity ?? card.initialFamiliarity;
      if (familiarity >= 10) {
        continue;
      }

      items.add(LearningQueueItem(card: card, familiarity: familiarity));
    }

    items.sort(_compareItems);
    return LearningQueueRound(groupId: groupId, items: items);
  }
}

int _compareItems(LearningQueueItem left, LearningQueueItem right) {
  final familiarity = left.familiarity.compareTo(right.familiarity);
  if (familiarity != 0) {
    return familiarity;
  }

  final normalizedWord = _normalizeWord(
    left.frenchWord,
  ).compareTo(_normalizeWord(right.frenchWord));
  if (normalizedWord != 0) {
    return normalizedWord;
  }

  final originalWord = left.frenchWord.compareTo(right.frenchWord);
  if (originalWord != 0) {
    return originalWord;
  }

  return left.cardKey.compareTo(right.cardKey);
}

String _normalizeWord(String value) {
  return value.trim().toLowerCase();
}
