import '../models/models.dart';
import 'group_repository.dart';
import 'repository_base.dart';
import 'user_state_repository.dart';

final class GroupProgress {
  const GroupProgress({
    required this.groupId,
    required this.visibleCardCount,
    required this.familiaritySum,
    required this.percent,
  });

  final String groupId;
  final int visibleCardCount;
  final int familiaritySum;
  final double percent;

  String get displayPercent => '${percent.toStringAsFixed(1)}%';
}

final class SqliteGroupRepository extends RepositoryBase
    implements GroupRepository, CardFamiliarityUpdater {
  SqliteGroupRepository(super.appDatabase);

  @override
  Future<GroupRepositorySnapshot> loadSnapshot(String userId) async {
    final db = await database;
    final libraryRows = await db.query(
      'libraries',
      orderBy: 'updated_at DESC',
      limit: 1,
    );

    if (libraryRows.isEmpty) {
      return const GroupRepositorySnapshot(
        library: null,
        groups: <VocabularyGroup>[],
        cards: <Card>[],
        memberships: <CardGroupMembership>[],
        userCardStates: <UserCardState>[],
        userGroupRemovals: <UserGroupRemoval>[],
        pendingSyncGroupIds: <String>{},
        syncStatusText: 'Server offline · Local mode',
      );
    }

    final library = _libraryFromRow(libraryRows.single);
    final groups = await _groupsForLibrary(library.id);
    final cards = await _cardsForLibrary(library.id);
    final memberships = await _membershipsForGroups(
      groups.map((group) => group.id).toList(growable: false),
    );
    final userCardStates = await _userCardStates(userId);
    final userGroupRemovals = await _userGroupRemovals(userId);
    final pendingSyncGroupIds = await _pendingSyncGroupIds(
      userId: userId,
      libraryId: library.id,
    );
    final syncStatusText = await _syncStatusText(userId);

    return GroupRepositorySnapshot(
      library: library,
      groups: groups,
      cards: cards,
      memberships: memberships,
      userCardStates: userCardStates,
      userGroupRemovals: userGroupRemovals,
      pendingSyncGroupIds: pendingSyncGroupIds,
      syncStatusText: syncStatusText,
    );
  }

  @override
  Future<void> setCardFamiliarity({
    required String userId,
    required String cardKey,
    required int familiarity,
    DateTime? updatedAt,
  }) async {
    await UserStateRepository(appDatabase).saveFamiliarityRating(
      userId: userId,
      cardKey: cardKey,
      familiarity: familiarity,
      visibilityStates: const <String, bool>{},
      lastStudiedAt: updatedAt,
      updatedAt: updatedAt,
    );
  }

  Future<List<VocabularyGroup>> listByLibrary(String libraryId) {
    return _groupsForLibrary(libraryId);
  }

  Future<GroupProgress> progressForGroup({
    required String userId,
    required String groupId,
  }) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT
        COUNT(*) AS visible_count,
        COALESCE(SUM(COALESCE(user_card_states.familiarity, 0)), 0)
          AS familiarity_sum
      FROM card_group_memberships
      JOIN cards ON cards.card_key = card_group_memberships.card_key
      LEFT JOIN user_card_states
        ON user_card_states.user_id = ?
       AND user_card_states.card_key = card_group_memberships.card_key
      LEFT JOIN user_group_removals
        ON user_group_removals.user_id = ?
       AND user_group_removals.group_id = card_group_memberships.group_id
       AND user_group_removals.card_key = card_group_memberships.card_key
      WHERE card_group_memberships.group_id = ?
        AND cards.archived = 0
        AND COALESCE(user_card_states.is_deleted_global, 0) = 0
        AND COALESCE(user_group_removals.is_removed, 0) = 0
      ''',
      [userId, userId, groupId],
    );
    final row = rows.single;
    final visibleCount = (row['visible_count']! as num).toInt();
    final familiaritySum = (row['familiarity_sum']! as num).toInt();
    final percent = visibleCount == 0
        ? 0.0
        : double.parse(
            ((familiaritySum / (visibleCount * 10)) * 100).toStringAsFixed(1),
          );

    return GroupProgress(
      groupId: groupId,
      visibleCardCount: visibleCount,
      familiaritySum: familiaritySum,
      percent: percent,
    );
  }

  Future<List<VocabularyGroup>> _groupsForLibrary(String libraryId) async {
    final db = await database;
    final rows = await db.query(
      'vocabulary_groups',
      where: 'library_id = ?',
      whereArgs: [libraryId],
      orderBy: 'sort_order ASC, name ASC',
    );
    return rows.map(_groupFromRow).toList(growable: false);
  }

  Future<List<Card>> _cardsForLibrary(String libraryId) async {
    final db = await database;
    final rows = await db.query(
      'cards',
      where: 'library_id = ?',
      whereArgs: [libraryId],
      orderBy: 'card_key ASC',
    );
    return rows.map(_cardFromRow).toList(growable: false);
  }

  Future<List<CardGroupMembership>> _membershipsForGroups(
    List<String> groupIds,
  ) async {
    if (groupIds.isEmpty) {
      return const <CardGroupMembership>[];
    }
    final db = await database;
    final placeholders = List<String>.filled(groupIds.length, '?').join(',');
    final rows = await db.rawQuery('''
      SELECT group_id, card_key, sort_order
      FROM card_group_memberships
      WHERE group_id IN ($placeholders)
      ORDER BY group_id ASC, sort_order ASC, card_key ASC
      ''', groupIds);
    return rows.map(_membershipFromRow).toList(growable: false);
  }

  Future<List<UserCardState>> _userCardStates(String userId) async {
    final db = await database;
    final rows = await db.query(
      'user_card_states',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    return rows.map(_userCardStateFromRow).toList(growable: false);
  }

  Future<List<UserGroupRemoval>> _userGroupRemovals(String userId) async {
    final db = await database;
    final rows = await db.query(
      'user_group_removals',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    return rows.map(_userGroupRemovalFromRow).toList(growable: false);
  }

  Future<Set<String>> _pendingSyncGroupIds({
    required String userId,
    required String libraryId,
  }) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT DISTINCT card_group_memberships.group_id AS group_id
      FROM user_card_states
      JOIN card_group_memberships
        ON card_group_memberships.card_key = user_card_states.card_key
      JOIN vocabulary_groups
        ON vocabulary_groups.id = card_group_memberships.group_id
      WHERE user_card_states.user_id = ?
        AND user_card_states.sync_status = 'pending'
        AND vocabulary_groups.library_id = ?
      UNION
      SELECT DISTINCT user_group_removals.group_id AS group_id
      FROM user_group_removals
      JOIN vocabulary_groups
        ON vocabulary_groups.id = user_group_removals.group_id
      WHERE user_group_removals.user_id = ?
        AND user_group_removals.sync_status = 'pending'
        AND vocabulary_groups.library_id = ?
      ''',
      [userId, libraryId, userId, libraryId],
    );
    return {for (final row in rows) row['group_id']! as String};
  }

  Future<String> _syncStatusText(String userId) async {
    final db = await database;
    final pendingRows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS count
      FROM sync_queue
      WHERE user_id = ? AND status = 'pending'
      ''',
      [userId],
    );
    final pendingCount = (pendingRows.single['count']! as num).toInt();
    if (pendingCount > 0) {
      return '$pendingCount changes waiting to sync';
    }
    return 'Connected · Synced';
  }
}

Library _libraryFromRow(Map<String, Object?> row) {
  return Library(
    id: row['id']! as String,
    version: row['version']! as String,
    name: row['name']! as String,
    createdAt: DateTime.parse(row['created_at']! as String).toUtc(),
    updatedAt: DateTime.parse(row['updated_at']! as String).toUtc(),
  );
}

VocabularyGroup _groupFromRow(Map<String, Object?> row) {
  return VocabularyGroup(
    id: row['id']! as String,
    libraryId: row['library_id']! as String,
    name: row['name']! as String,
    sortOrder: (row['sort_order']! as num).toInt(),
  );
}

Card _cardFromRow(Map<String, Object?> row) {
  return Card(
    cardKey: row['card_key']! as String,
    libraryId: row['library_id']! as String,
    wordType: row['word_type']! as String,
    frenchWord: row['french_word']! as String,
    zhTranslation: row['zh_translation'] as String?,
    enTranslation: row['en_translation'] as String?,
    conceptExplanation: row['concept_explanation'] as String?,
    initialFamiliarity: (row['initial_familiarity']! as num).toInt(),
    archived: intToBool(row['archived']),
  );
}

CardGroupMembership _membershipFromRow(Map<String, Object?> row) {
  return CardGroupMembership(
    groupId: row['group_id']! as String,
    cardKey: row['card_key']! as String,
    sortOrder: (row['sort_order']! as num).toInt(),
  );
}

UserCardState _userCardStateFromRow(Map<String, Object?> row) {
  return UserCardState(
    userId: row['user_id']! as String,
    cardKey: row['card_key']! as String,
    familiarity: (row['familiarity']! as num).toInt(),
    isMastered: intToBool(row['is_mastered']),
    isDeletedGlobal: intToBool(row['is_deleted_global']),
    lastStudiedAt: row['last_studied_at'] == null
        ? null
        : DateTime.parse(row['last_studied_at']! as String).toUtc(),
    updatedAt: DateTime.parse(row['updated_at']! as String).toUtc(),
    syncStatus: SyncStatus.parse(row['sync_status']! as String),
  );
}

UserGroupRemoval _userGroupRemovalFromRow(Map<String, Object?> row) {
  return UserGroupRemoval(
    userId: row['user_id']! as String,
    groupId: row['group_id']! as String,
    cardKey: row['card_key']! as String,
    isRemoved: intToBool(row['is_removed']),
    updatedAt: DateTime.parse(row['updated_at']! as String).toUtc(),
  );
}
