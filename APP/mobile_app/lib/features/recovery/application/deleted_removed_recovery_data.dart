import 'package:french_vocab_mobile/data/models/models.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';

final class DeletedRemovedRecoveryData {
  const DeletedRemovedRecoveryData({
    required this.globallyDeleted,
    required this.removedFromGroups,
  });

  final List<GloballyDeletedRecoveryItem> globallyDeleted;
  final List<GroupRemovedRecoveryItem> removedFromGroups;

  bool get isEmpty => globallyDeleted.isEmpty && removedFromGroups.isEmpty;
}

sealed class RecoveryCardListItem {
  const RecoveryCardListItem({required this.card, required this.userState});

  final Card card;
  final UserCardState? userState;

  String get cardKey => card.cardKey;

  int get familiarity => userState?.familiarity ?? card.initialFamiliarity;

  String get summary {
    final parts = <String>[
      if (card.zhTranslation != null && card.zhTranslation!.isNotEmpty)
        card.zhTranslation!,
      if (card.enTranslation != null && card.enTranslation!.isNotEmpty)
        card.enTranslation!,
    ];
    return parts.isEmpty ? card.cardKey : parts.join(' / ');
  }

  String get sourceGroupLabel;

  String get statusLabel;
}

final class GloballyDeletedRecoveryItem extends RecoveryCardListItem {
  const GloballyDeletedRecoveryItem({
    required super.card,
    required super.userState,
    required this.sourceGroups,
  });

  final List<VocabularyGroup> sourceGroups;

  @override
  String get sourceGroupLabel {
    if (sourceGroups.isEmpty) {
      return 'No source group';
    }
    return sourceGroups.map((group) => group.name).join(' / ');
  }

  @override
  String get statusLabel => 'deleted';
}

final class GroupRemovedRecoveryItem extends RecoveryCardListItem {
  const GroupRemovedRecoveryItem({
    required super.card,
    required super.userState,
    required this.group,
    required this.removal,
  });

  final VocabularyGroup group;
  final UserGroupRemoval removal;

  @override
  String get sourceGroupLabel => group.name;

  @override
  String get statusLabel => 'removed';
}

DeletedRemovedRecoveryData buildDeletedRemovedRecoveryData({
  required GroupRepositorySnapshot snapshot,
  required String userId,
}) {
  final cardsByKey = <String, Card>{
    for (final card in snapshot.cards)
      if (!card.archived) card.cardKey: card,
  };
  final groupsById = <String, VocabularyGroup>{
    for (final group in snapshot.groups) group.id: group,
  };
  final userStatesByCardKey = <String, UserCardState>{
    for (final state in snapshot.userCardStates)
      if (state.userId == userId) state.cardKey: state,
  };
  final membershipsByCardKey = <String, List<CardGroupMembership>>{};
  for (final membership in snapshot.memberships) {
    membershipsByCardKey
        .putIfAbsent(membership.cardKey, () => <CardGroupMembership>[])
        .add(membership);
  }

  final globallyDeleted = <GloballyDeletedRecoveryItem>[];
  for (final state in userStatesByCardKey.values) {
    if (!state.isDeletedGlobal) {
      continue;
    }
    final card = cardsByKey[state.cardKey];
    if (card == null) {
      continue;
    }
    final sourceGroups = <VocabularyGroup>[
      for (final membership
          in membershipsByCardKey[state.cardKey] ?? <CardGroupMembership>[])
        if (groupsById[membership.groupId] != null)
          groupsById[membership.groupId]!,
    ];
    globallyDeleted.add(
      GloballyDeletedRecoveryItem(
        card: card,
        userState: state,
        sourceGroups: sourceGroups,
      ),
    );
  }

  final removedFromGroups = <GroupRemovedRecoveryItem>[];
  for (final removal in snapshot.userGroupRemovals) {
    if (removal.userId != userId || !removal.isRemoved) {
      continue;
    }
    final card = cardsByKey[removal.cardKey];
    final group = groupsById[removal.groupId];
    if (card == null || group == null) {
      continue;
    }
    removedFromGroups.add(
      GroupRemovedRecoveryItem(
        card: card,
        userState: userStatesByCardKey[removal.cardKey],
        group: group,
        removal: removal,
      ),
    );
  }

  globallyDeleted.sort(_compareRecoveryItems);
  removedFromGroups.sort((left, right) {
    final groupCompare = left.group.sortOrder.compareTo(right.group.sortOrder);
    if (groupCompare != 0) {
      return groupCompare;
    }
    return _compareRecoveryItems(left, right);
  });

  return DeletedRemovedRecoveryData(
    globallyDeleted: globallyDeleted,
    removedFromGroups: removedFromGroups,
  );
}

int _compareRecoveryItems(
  RecoveryCardListItem left,
  RecoveryCardListItem right,
) {
  final wordCompare = left.card.frenchWord.toLowerCase().compareTo(
        right.card.frenchWord,
      );
  if (wordCompare != 0) {
    return wordCompare;
  }
  return left.card.cardKey.compareTo(right.card.cardKey);
}
