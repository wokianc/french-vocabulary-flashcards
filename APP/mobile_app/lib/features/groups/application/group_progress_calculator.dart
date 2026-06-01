import 'package:french_vocab_mobile/data/models/models.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/groups/domain/group_dashboard_item.dart';

class GroupProgressCalculator {
  const GroupProgressCalculator();

  HomeDashboardData calculate({
    required GroupRepositorySnapshot snapshot,
    required String userId,
  }) {
    final library = snapshot.library;
    if (library == null) {
      return HomeDashboardData(
        libraryName: 'French Vocabulary',
        syncStatusText: snapshot.syncStatusText,
        groups: const <GroupDashboardItem>[],
        hasLibrary: false,
      );
    }

    final cardsByKey = {
      for (final card in snapshot.cards) card.cardKey: card,
    };
    final statesByKey = {
      for (final state in snapshot.userCardStates)
        if (state.userId == userId) state.cardKey: state,
    };
    final removedKeys = {
      for (final removal in snapshot.userGroupRemovals)
        if (removal.userId == userId && removal.isRemoved)
          _groupCardKey(removal.groupId, removal.cardKey),
    };

    final sortedGroups = [...snapshot.groups]..sort((left, right) {
        final sortOrder = left.sortOrder.compareTo(right.sortOrder);
        if (sortOrder != 0) {
          return sortOrder;
        }
        return left.name.compareTo(right.name);
      });

    final items = <GroupDashboardItem>[
      for (final group in sortedGroups)
        _calculateGroup(
          groupId: group.id,
          groupName: group.name,
          memberships: snapshot.memberships
              .where((membership) => membership.groupId == group.id),
          cardsByKey: cardsByKey,
          statesByKey: statesByKey,
          removedKeys: removedKeys,
          explicitPendingGroupIds: snapshot.pendingSyncGroupIds,
        ),
    ];

    return HomeDashboardData(
      libraryName: library.name,
      syncStatusText: snapshot.syncStatusText,
      groups: items,
      hasLibrary: true,
    );
  }

  GroupDashboardItem _calculateGroup({
    required String groupId,
    required String groupName,
    required Iterable<CardGroupMembership> memberships,
    required Map<String, Card> cardsByKey,
    required Map<String, UserCardState> statesByKey,
    required Set<String> removedKeys,
    required Set<String> explicitPendingGroupIds,
  }) {
    var visibleCardCount = 0;
    var familiaritySum = 0;
    var hasPendingSync = explicitPendingGroupIds.contains(groupId);

    for (final membership in memberships) {
      final cardKey = membership.cardKey;
      final card = cardsByKey[cardKey];
      if (card == null || card.archived) {
        continue;
      }

      final state = statesByKey[cardKey];
      if (state?.isDeletedGlobal ?? false) {
        continue;
      }
      if (removedKeys.contains(_groupCardKey(groupId, cardKey))) {
        continue;
      }

      visibleCardCount += 1;
      final familiarity = state?.familiarity ?? card.initialFamiliarity;
      familiaritySum += familiarity.clamp(0, 10).toInt();
      hasPendingSync =
          hasPendingSync || state?.syncStatus == SyncStatus.pending;
    }

    final progressPercent = visibleCardCount == 0
        ? 0.0
        : familiaritySum / (visibleCardCount * 10) * 100;

    return GroupDashboardItem(
      id: groupId,
      name: groupName,
      visibleCardCount: visibleCardCount,
      progressPercent: progressPercent,
      hasPendingSync: hasPendingSync,
    );
  }

  static String _groupCardKey(String groupId, String cardKey) {
    return '$groupId::$cardKey';
  }
}
