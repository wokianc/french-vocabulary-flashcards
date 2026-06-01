import 'package:french_vocab_mobile/data/models/models.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/in_memory_group_repository.dart';
import 'package:french_vocab_mobile/features/recovery/data/card_recovery_actions.dart';

final class InMemoryRecoveryStore
    implements GroupRepository, CardRecoveryActions {
  InMemoryRecoveryStore({GroupRepository? seedRepository})
      : _seedRepository = seedRepository ?? InMemoryGroupRepository();

  final GroupRepository _seedRepository;
  GroupRepositorySnapshot? _snapshot;

  @override
  Future<GroupRepositorySnapshot> loadSnapshot(String userId) async {
    return _ensureSnapshot(userId);
  }

  @override
  Future<void> saveGlobalDeletion({
    required String userId,
    required String cardKey,
    required bool isDeletedGlobal,
    DateTime? updatedAt,
  }) async {
    final snapshot = await _ensureSnapshot(userId);
    final timestamp = (updatedAt ?? DateTime.now()).toUtc();
    final states = List<UserCardState>.of(snapshot.userCardStates);
    final index = states.indexWhere(
      (state) => state.userId == userId && state.cardKey == cardKey,
    );
    final existing = index < 0 ? null : states[index];
    final card = _cardByKey(snapshot, cardKey);
    final updated = UserCardState(
      userId: userId,
      cardKey: cardKey,
      familiarity: existing?.familiarity ?? card?.initialFamiliarity ?? 0,
      isMastered: existing?.isMastered ?? false,
      isDeletedGlobal: isDeletedGlobal,
      lastStudiedAt: existing?.lastStudiedAt,
      updatedAt: timestamp,
      syncStatus: SyncStatus.pending,
    );
    if (index < 0) {
      states.add(updated);
    } else {
      states[index] = updated;
    }
    _snapshot = _copySnapshot(snapshot, userCardStates: states);
  }

  @override
  Future<void> saveGroupRemoval({
    required String userId,
    required String groupId,
    required String cardKey,
    required bool isRemoved,
    DateTime? updatedAt,
  }) async {
    final snapshot = await _ensureSnapshot(userId);
    final removals = List<UserGroupRemoval>.of(snapshot.userGroupRemovals);
    removals.removeWhere(
      (removal) =>
          removal.userId == userId &&
          removal.groupId == groupId &&
          removal.cardKey == cardKey,
    );
    if (isRemoved) {
      removals.add(
        UserGroupRemoval(
          userId: userId,
          groupId: groupId,
          cardKey: cardKey,
          isRemoved: true,
          updatedAt: (updatedAt ?? DateTime.now()).toUtc(),
        ),
      );
    }
    _snapshot = _copySnapshot(snapshot, userGroupRemovals: removals);
  }

  Future<GroupRepositorySnapshot> _ensureSnapshot(String userId) async {
    final existing = _snapshot;
    if (existing != null) {
      return existing;
    }
    final seeded = await _seedRepository.loadSnapshot(userId);
    final snapshot = _copySnapshot(seeded);
    _snapshot = snapshot;
    return snapshot;
  }
}

Card? _cardByKey(GroupRepositorySnapshot snapshot, String cardKey) {
  for (final card in snapshot.cards) {
    if (card.cardKey == cardKey) {
      return card;
    }
  }
  return null;
}

GroupRepositorySnapshot _copySnapshot(
  GroupRepositorySnapshot snapshot, {
  List<UserCardState>? userCardStates,
  List<UserGroupRemoval>? userGroupRemovals,
}) {
  return GroupRepositorySnapshot(
    library: snapshot.library,
    groups: List<VocabularyGroup>.of(snapshot.groups),
    cards: List<Card>.of(snapshot.cards),
    memberships: List<CardGroupMembership>.of(snapshot.memberships),
    userCardStates: List<UserCardState>.of(
      userCardStates ?? snapshot.userCardStates,
    ),
    userGroupRemovals: List<UserGroupRemoval>.of(
      userGroupRemovals ?? snapshot.userGroupRemovals,
    ),
    pendingSyncGroupIds: Set<String>.of(snapshot.pendingSyncGroupIds),
    syncStatusText: snapshot.syncStatusText,
  );
}
