import '../models/models.dart';

abstract interface class GroupRepository {
  Future<GroupRepositorySnapshot> loadSnapshot(String userId);
}

abstract interface class CardFamiliarityUpdater {
  Future<void> setCardFamiliarity({
    required String userId,
    required String cardKey,
    required int familiarity,
    DateTime? updatedAt,
  });
}

class GroupRepositorySnapshot {
  const GroupRepositorySnapshot({
    required this.library,
    required this.groups,
    required this.cards,
    required this.memberships,
    required this.userCardStates,
    required this.userGroupRemovals,
    required this.pendingSyncGroupIds,
    required this.syncStatusText,
  });

  final Library? library;
  final List<VocabularyGroup> groups;
  final List<Card> cards;
  final List<CardGroupMembership> memberships;
  final List<UserCardState> userCardStates;
  final List<UserGroupRemoval> userGroupRemovals;
  final Set<String> pendingSyncGroupIds;
  final String syncStatusText;
}
