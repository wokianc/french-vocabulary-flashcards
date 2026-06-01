import 'package:french_vocab_mobile/data/fixtures/dev_library_fixture.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';

import '../models/models.dart';

class InMemoryGroupRepository
    implements GroupRepository, CardFamiliarityUpdater {
  InMemoryGroupRepository({GroupRepositorySnapshot? snapshot})
      : _snapshot = snapshot ??
            DevLibraryFixture.snapshot(userId: DevLibraryFixture.defaultUserId);

  static const String defaultUserId = DevLibraryFixture.defaultUserId;

  GroupRepositorySnapshot _snapshot;

  @override
  Future<GroupRepositorySnapshot> loadSnapshot(String userId) async {
    return _snapshot;
  }

  @override
  Future<void> setCardFamiliarity({
    required String userId,
    required String cardKey,
    required int familiarity,
    DateTime? updatedAt,
  }) async {
    final timestamp = (updatedAt ?? DateTime.now()).toUtc();
    final existingIndex = _snapshot.userCardStates.indexWhere(
      (state) => state.userId == userId && state.cardKey == cardKey,
    );
    final existing =
        existingIndex == -1 ? null : _snapshot.userCardStates[existingIndex];
    final nextState = UserCardState(
      userId: userId,
      cardKey: cardKey,
      familiarity: familiarity,
      isDeletedGlobal: existing?.isDeletedGlobal ?? false,
      lastStudiedAt: timestamp,
      updatedAt: timestamp,
      syncStatus: SyncStatus.pending,
    );
    final nextStates = <UserCardState>[
      for (var i = 0; i < _snapshot.userCardStates.length; i += 1)
        if (i == existingIndex) nextState else _snapshot.userCardStates[i],
      if (existingIndex == -1) nextState,
    ];
    final pendingGroups = <String>{
      ..._snapshot.pendingSyncGroupIds,
      for (final membership in _snapshot.memberships)
        if (membership.cardKey == cardKey) membership.groupId,
    };
    final pendingCount = nextStates
        .where(
          (state) =>
              state.userId == userId && state.syncStatus == SyncStatus.pending,
        )
        .length;

    _snapshot = GroupRepositorySnapshot(
      library: _snapshot.library,
      groups: _snapshot.groups,
      cards: _snapshot.cards,
      memberships: _snapshot.memberships,
      userCardStates: nextStates,
      userGroupRemovals: _snapshot.userGroupRemovals,
      pendingSyncGroupIds: pendingGroups,
      syncStatusText: pendingCount == 0
          ? _snapshot.syncStatusText
          : '$pendingCount changes waiting to sync',
    );
  }
}
