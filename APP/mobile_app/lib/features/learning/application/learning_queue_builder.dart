import 'package:french_vocab_mobile/data/repositories/group_repository.dart';

final class LearningQueueItem {
  const LearningQueueItem({
    required this.cardKey,
    required this.frenchWord,
    required this.familiarity,
  });

  final String cardKey;
  final String frenchWord;
  final int familiarity;
}

final class LearningQueueBuilder {
  const LearningQueueBuilder();

  List<LearningQueueItem> build({
    required GroupRepositorySnapshot snapshot,
    required String groupId,
    required String userId,
  }) {
    final cardsByKey = {for (final card in snapshot.cards) card.cardKey: card};
    final statesByKey = {
      for (final state in snapshot.userCardStates)
        if (state.userId == userId) state.cardKey: state,
    };
    final removedKeys = {
      for (final removal in snapshot.userGroupRemovals)
        if (removal.userId == userId && removal.isRemoved)
          _groupCardKey(removal.groupId, removal.cardKey),
    };

    final items = <LearningQueueItem>[];
    for (final membership in snapshot.memberships.where(
      (item) => item.groupId == groupId,
    )) {
      final card = cardsByKey[membership.cardKey];
      if (card == null || card.archived) {
        continue;
      }

      final state = statesByKey[card.cardKey];
      if (state?.isDeletedGlobal ?? false) {
        continue;
      }
      if (removedKeys.contains(_groupCardKey(groupId, card.cardKey))) {
        continue;
      }

      final familiarity =
          (state?.familiarity ?? card.initialFamiliarity).clamp(0, 10).toInt();
      if (familiarity >= 10 || (state?.isMastered ?? false)) {
        continue;
      }

      items.add(
        LearningQueueItem(
          cardKey: card.cardKey,
          frenchWord: card.frenchWord,
          familiarity: familiarity,
        ),
      );
    }

    items.sort((left, right) {
      final familiarity = left.familiarity.compareTo(right.familiarity);
      if (familiarity != 0) {
        return familiarity;
      }
      final word = left.frenchWord.compareTo(right.frenchWord);
      if (word != 0) {
        return word;
      }
      return left.cardKey.compareTo(right.cardKey);
    });
    return List<LearningQueueItem>.unmodifiable(items);
  }

  static String _groupCardKey(String groupId, String cardKey) {
    return '$groupId::$cardKey';
  }
}
