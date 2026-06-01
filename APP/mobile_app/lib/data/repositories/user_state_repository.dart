import 'package:sqflite/sqflite.dart';

import '../api/mobile_contracts.dart';
import '../models/models.dart';
import 'repository_base.dart';
import 'sync_queue_repository.dart';

final class UserStateRepository extends RepositoryBase {
  UserStateRepository(super.appDatabase);

  Future<void> saveFamiliarityRating({
    required String userId,
    required String cardKey,
    required int familiarity,
    required Map<String, bool> visibilityStates,
    int? currentImageIndex,
    DateTime? lastStudiedAt,
    DateTime? updatedAt,
  }) async {
    final timestamp = (updatedAt ?? DateTime.now()).toUtc();
    final state = UserCardState(
      userId: userId,
      cardKey: cardKey,
      familiarity: familiarity,
      isMastered: familiarity == 10,
      isDeletedGlobal: false,
      lastStudiedAt: lastStudiedAt ?? timestamp,
      updatedAt: timestamp,
      syncStatus: SyncStatus.pending,
    );
    final db = await database;
    await db.transaction((txn) async {
      await _upsertCardState(txn, state);
      await _enqueue(
        txn,
        userId: userId,
        entityType: SyncEntityTypes.userCardState,
        entityKey: cardKey,
        payload: state.toSyncJson(),
        timestamp: timestamp,
      );

      for (final entry in visibilityStates.entries) {
        final visibility = UserElementVisibilityState(
          userId: userId,
          cardKey: cardKey,
          elementKey: entry.key,
          isVisible: entry.value,
          updatedAt: timestamp,
        );
        await _upsertVisibility(txn, visibility, SyncStatus.pending);
        await _enqueue(
          txn,
          userId: userId,
          entityType: SyncEntityTypes.userElementVisibility,
          entityKey: _compositeKey(cardKey, entry.key),
          payload: visibility.toSyncJson(),
          timestamp: timestamp,
        );
      }

      if (currentImageIndex != null) {
        final imageState = UserImageState(
          userId: userId,
          cardKey: cardKey,
          currentImageIndex: currentImageIndex,
          updatedAt: timestamp,
        );
        await _upsertImageState(txn, imageState, SyncStatus.pending);
        await _enqueue(
          txn,
          userId: userId,
          entityType: SyncEntityTypes.userImageState,
          entityKey: cardKey,
          payload: imageState.toSyncJson(),
          timestamp: timestamp,
        );
      }
    });
  }

  Future<void> saveTextOverride({
    required String userId,
    required String cardKey,
    required String fieldKey,
    required String? overrideText,
    DateTime? updatedAt,
  }) async {
    final timestamp = (updatedAt ?? DateTime.now()).toUtc();
    final override = UserTextOverride(
      userId: userId,
      cardKey: cardKey,
      fieldKey: fieldKey,
      overrideText: overrideText,
      updatedAt: timestamp,
    );
    final db = await database;
    await db.transaction((txn) async {
      await _upsertTextOverride(txn, override, SyncStatus.pending);
      await _enqueue(
        txn,
        userId: userId,
        entityType: SyncEntityTypes.userTextOverride,
        entityKey: _compositeKey(cardKey, fieldKey),
        payload: override.toSyncJson(),
        timestamp: timestamp,
      );
    });
  }

  Future<void> saveGlobalDeletion({
    required String userId,
    required String cardKey,
    required bool isDeletedGlobal,
    DateTime? updatedAt,
  }) async {
    final timestamp = (updatedAt ?? DateTime.now()).toUtc();
    final db = await database;
    await db.transaction((txn) async {
      final existing = await _cardStateRow(
        txn,
        userId: userId,
        cardKey: cardKey,
      );
      final state = UserCardState(
        userId: userId,
        cardKey: cardKey,
        familiarity: _intValue(existing?['familiarity']) ?? 0,
        isMastered: intToBool(existing?['is_mastered']),
        isDeletedGlobal: isDeletedGlobal,
        lastStudiedAt: _dateValue(existing?['last_studied_at']),
        updatedAt: timestamp,
        syncStatus: SyncStatus.pending,
      );
      await _upsertCardState(txn, state);
      final change = UserDeletedCardChange(
        cardKey: cardKey,
        isDeletedGlobal: isDeletedGlobal,
        updatedAt: timestamp,
      );
      await _enqueue(
        txn,
        userId: userId,
        entityType: SyncEntityTypes.userDeletedCard,
        entityKey: cardKey,
        operation: isDeletedGlobal ? 'delete' : 'restore',
        payload: change.toJson(),
        timestamp: timestamp,
      );
    });
  }

  Future<void> saveGroupRemoval({
    required String userId,
    required String groupId,
    required String cardKey,
    required bool isRemoved,
    DateTime? updatedAt,
  }) async {
    final timestamp = (updatedAt ?? DateTime.now()).toUtc();
    final removal = UserGroupRemoval(
      userId: userId,
      groupId: groupId,
      cardKey: cardKey,
      isRemoved: isRemoved,
      updatedAt: timestamp,
    );
    final db = await database;
    await db.transaction((txn) async {
      await _upsertGroupRemoval(txn, removal, SyncStatus.pending);
      await _enqueue(
        txn,
        userId: userId,
        entityType: SyncEntityTypes.userGroupRemoval,
        entityKey: _compositeKey(groupId, cardKey),
        operation: isRemoved ? 'remove' : 'restore',
        payload: removal.toSyncJson(),
        timestamp: timestamp,
      );
    });
  }

  Future<void> applyRemoteChanges({
    required String userId,
    required SyncChanges changes,
    DateTime? appliedAt,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final change in changes.userCardState) {
        final state = UserCardState(
          userId: userId,
          cardKey: change.cardKey,
          familiarity: change.familiarity,
          isMastered: change.isMastered,
          isDeletedGlobal: change.isDeletedGlobal ?? false,
          lastStudiedAt: change.lastStudiedAt,
          updatedAt: change.updatedAt,
          syncStatus: SyncStatus.synced,
        );
        if (await _remoteWins(
          txn,
          userId: userId,
          entityType: SyncEntityTypes.userCardState,
          cardKey: state.cardKey,
          updatedAt: state.updatedAt,
        )) {
          await _upsertCardState(txn, state);
          await _clearResolvedQueue(
            txn,
            userId: userId,
            entityType: SyncEntityTypes.userCardState,
            entityKey: state.cardKey,
            remoteUpdatedAt: state.updatedAt,
            timestamp: appliedAt,
          );
        }
      }

      for (final change in changes.userDeletedCards) {
        if (await _remoteWins(
          txn,
          userId: userId,
          entityType: SyncEntityTypes.userDeletedCard,
          cardKey: change.cardKey,
          updatedAt: change.updatedAt,
        )) {
          await _applyDeletedCardChange(txn, userId, change);
          await _clearResolvedQueue(
            txn,
            userId: userId,
            entityType: SyncEntityTypes.userDeletedCard,
            entityKey: change.cardKey,
            remoteUpdatedAt: change.updatedAt,
            timestamp: appliedAt,
          );
        }
      }

      for (final change in changes.userElementVisibility) {
        final visibility = UserElementVisibilityState(
          userId: userId,
          cardKey: change.cardKey,
          elementKey: change.elementKey,
          isVisible: change.isVisible,
          updatedAt: change.updatedAt,
        );
        final entityKey = _compositeKey(change.cardKey, change.elementKey);
        if (await _remoteWins(
          txn,
          userId: userId,
          entityType: SyncEntityTypes.userElementVisibility,
          entityKey: entityKey,
          updatedAt: change.updatedAt,
        )) {
          await _upsertVisibility(txn, visibility, SyncStatus.synced);
          await _clearResolvedQueue(
            txn,
            userId: userId,
            entityType: SyncEntityTypes.userElementVisibility,
            entityKey: entityKey,
            remoteUpdatedAt: change.updatedAt,
            timestamp: appliedAt,
          );
        }
      }

      for (final change in changes.userImageState) {
        final imageState = UserImageState(
          userId: userId,
          cardKey: change.cardKey,
          currentImageIndex: change.currentImageIndex,
          updatedAt: change.updatedAt,
        );
        if (await _remoteWins(
          txn,
          userId: userId,
          entityType: SyncEntityTypes.userImageState,
          cardKey: change.cardKey,
          updatedAt: change.updatedAt,
        )) {
          await _upsertImageState(txn, imageState, SyncStatus.synced);
          await _clearResolvedQueue(
            txn,
            userId: userId,
            entityType: SyncEntityTypes.userImageState,
            entityKey: change.cardKey,
            remoteUpdatedAt: change.updatedAt,
            timestamp: appliedAt,
          );
        }
      }

      for (final change in changes.userTextOverrides) {
        final override = UserTextOverride(
          userId: userId,
          cardKey: change.cardKey,
          fieldKey: change.fieldKey,
          overrideText: change.overrideText,
          updatedAt: change.updatedAt,
        );
        final entityKey = _compositeKey(change.cardKey, change.fieldKey);
        if (await _remoteWins(
          txn,
          userId: userId,
          entityType: SyncEntityTypes.userTextOverride,
          entityKey: entityKey,
          updatedAt: change.updatedAt,
        )) {
          await _upsertTextOverride(txn, override, SyncStatus.synced);
          await _clearResolvedQueue(
            txn,
            userId: userId,
            entityType: SyncEntityTypes.userTextOverride,
            entityKey: entityKey,
            remoteUpdatedAt: change.updatedAt,
            timestamp: appliedAt,
          );
        }
      }

      for (final change in changes.userGroupRemovedCards) {
        final removal = UserGroupRemoval(
          userId: userId,
          groupId: change.groupId,
          cardKey: change.cardKey,
          isRemoved: change.isRemoved,
          updatedAt: change.updatedAt,
        );
        final entityKey = _compositeKey(change.groupId, change.cardKey);
        if (await _remoteWins(
          txn,
          userId: userId,
          entityType: SyncEntityTypes.userGroupRemoval,
          entityKey: entityKey,
          updatedAt: change.updatedAt,
        )) {
          await _upsertGroupRemoval(txn, removal, SyncStatus.synced);
          await _clearResolvedQueue(
            txn,
            userId: userId,
            entityType: SyncEntityTypes.userGroupRemoval,
            entityKey: entityKey,
            remoteUpdatedAt: change.updatedAt,
            timestamp: appliedAt,
          );
        }
      }
    });
  }

  Future<void> markEntitySynced({
    required String userId,
    required String entityType,
    required String entityKey,
  }) async {
    final db = await database;
    await _updateEntitySyncStatus(
      db,
      userId: userId,
      entityType: entityType,
      entityKey: entityKey,
      syncStatus: SyncStatus.synced,
    );
  }

  Future<void> markEntityConflict({
    required String userId,
    required String entityType,
    required String entityKey,
  }) async {
    final db = await database;
    await _updateEntitySyncStatus(
      db,
      userId: userId,
      entityType: entityType,
      entityKey: entityKey,
      syncStatus: SyncStatus.conflict,
    );
  }

  Future<DateTime?> lastSuccessfulSyncAt({required String userId}) async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [_lastSyncKey(userId)],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    final value = rows.single['value'] as String?;
    return value == null ? null : DateTime.parse(value).toUtc();
  }

  Future<void> setLastSuccessfulSyncAt({
    required String userId,
    required DateTime timestamp,
  }) async {
    final db = await database;
    await db.insert(
        'app_settings',
        {
          'key': _lastSyncKey(userId),
          'value': iso(timestamp),
          'value_type': 'datetime',
          'updated_at': iso(DateTime.now()),
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> pendingCount({required String userId}) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS count
      FROM sync_queue
      WHERE user_id = ? AND status = 'pending'
      ''',
      [userId],
    );
    return (rows.single['count']! as num).toInt();
  }
}

abstract final class SyncEntityTypes {
  static const userCardState = 'user_card_state';
  static const userDeletedCard = 'user_deleted_card';
  static const userElementVisibility = 'user_element_visibility';
  static const userImageState = 'user_image_state';
  static const userTextOverride = 'user_text_override';
  static const userGroupRemoval = 'user_group_removal';
}

Future<void> _enqueue(
  Transaction txn, {
  required String userId,
  required String entityType,
  required String entityKey,
  required JsonMap payload,
  required DateTime timestamp,
  String operation = 'upsert',
}) async {
  await upsertPendingSyncQueueItem(
    txn,
    userId: userId,
    entityType: entityType,
    entityKey: entityKey,
    operation: operation,
    payload: payload,
    timestamp: timestamp,
  );
}

Future<void> _upsertCardState(Transaction txn, UserCardState state) async {
  await txn.insert(
      'user_card_states',
      {
        'user_id': state.userId,
        'card_key': state.cardKey,
        'familiarity': state.familiarity,
        'is_mastered': boolToInt(state.isMastered),
        'is_deleted_global': boolToInt(state.isDeletedGlobal),
        'last_studied_at':
            state.lastStudiedAt == null ? null : iso(state.lastStudiedAt!),
        'updated_at': iso(state.updatedAt),
        'sync_status': state.syncStatus.value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace);
}

Future<void> _upsertVisibility(
  Transaction txn,
  UserElementVisibilityState state,
  SyncStatus syncStatus,
) async {
  await txn.insert(
      'user_element_visibility_states',
      {
        'user_id': state.userId,
        'card_key': state.cardKey,
        'element_key': state.elementKey,
        'is_visible': boolToInt(state.isVisible),
        'updated_at': iso(state.updatedAt),
        'sync_status': syncStatus.value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace);
}

Future<void> _upsertImageState(
  Transaction txn,
  UserImageState state,
  SyncStatus syncStatus,
) async {
  await txn.insert(
      'user_image_states',
      {
        'user_id': state.userId,
        'card_key': state.cardKey,
        'current_image_index': state.currentImageIndex,
        'updated_at': iso(state.updatedAt),
        'sync_status': syncStatus.value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace);
}

Future<void> _upsertTextOverride(
  Transaction txn,
  UserTextOverride state,
  SyncStatus syncStatus,
) async {
  if (state.overrideText == null) {
    await txn.delete(
      'user_text_overrides',
      where: 'user_id = ? AND card_key = ? AND field_key = ?',
      whereArgs: [state.userId, state.cardKey, state.fieldKey],
    );
    return;
  }
  await txn.insert(
      'user_text_overrides',
      {
        'user_id': state.userId,
        'card_key': state.cardKey,
        'field_key': state.fieldKey,
        'override_text': state.overrideText,
        'updated_at': iso(state.updatedAt),
        'sync_status': syncStatus.value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace);
}

Future<void> _upsertGroupRemoval(
  Transaction txn,
  UserGroupRemoval state,
  SyncStatus syncStatus,
) async {
  if (!state.isRemoved) {
    await txn.delete(
      'user_group_removals',
      where: 'user_id = ? AND group_id = ? AND card_key = ?',
      whereArgs: [state.userId, state.groupId, state.cardKey],
    );
    return;
  }
  await txn.insert(
      'user_group_removals',
      {
        'user_id': state.userId,
        'group_id': state.groupId,
        'card_key': state.cardKey,
        'is_removed': boolToInt(state.isRemoved),
        'updated_at': iso(state.updatedAt),
        'sync_status': syncStatus.value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace);
}

Future<void> _applyDeletedCardChange(
  Transaction txn,
  String userId,
  UserDeletedCardChange change,
) async {
  final existing = await _cardStateRow(
    txn,
    userId: userId,
    cardKey: change.cardKey,
  );
  final state = UserCardState(
    userId: userId,
    cardKey: change.cardKey,
    familiarity: _intValue(existing?['familiarity']) ?? 0,
    isMastered: intToBool(existing?['is_mastered']),
    isDeletedGlobal: change.isDeletedGlobal,
    lastStudiedAt: _dateValue(existing?['last_studied_at']),
    updatedAt: change.updatedAt,
    syncStatus: SyncStatus.synced,
  );
  await _upsertCardState(txn, state);
}

Future<bool> _remoteWins(
  Transaction txn, {
  required String userId,
  required String entityType,
  required DateTime updatedAt,
  String? cardKey,
  String? entityKey,
}) async {
  final existingUpdatedAt = await _existingUpdatedAt(
    txn,
    userId: userId,
    entityType: entityType,
    cardKey: cardKey,
    entityKey: entityKey,
  );
  final queuedUpdatedAt = await _unresolvedQueueUpdatedAt(
    txn,
    userId: userId,
    entityType: entityType,
    cardKey: cardKey,
    entityKey: entityKey,
  );
  final localUpdatedAt = _maxDateTime(existingUpdatedAt, queuedUpdatedAt);
  return localUpdatedAt == null || !localUpdatedAt.isAfter(updatedAt);
}

Future<DateTime?> _unresolvedQueueUpdatedAt(
  Transaction txn, {
  required String userId,
  required String entityType,
  String? cardKey,
  String? entityKey,
}) async {
  final queueKey = entityKey ?? cardKey;
  if (queueKey == null) {
    return null;
  }
  final rows = await txn.query(
    'sync_queue',
    columns: ['updated_at'],
    where: '''
      user_id = ?
      AND entity_type = ?
      AND entity_key = ?
      AND status IN ('pending', 'failed', 'conflict')
    ''',
    whereArgs: [userId, entityType, queueKey],
    orderBy: 'updated_at DESC',
    limit: 1,
  );
  return _updatedAtFromRows(rows);
}

Future<DateTime?> _existingUpdatedAt(
  Transaction txn, {
  required String userId,
  required String entityType,
  String? cardKey,
  String? entityKey,
}) async {
  if (entityType == SyncEntityTypes.userCardState ||
      entityType == SyncEntityTypes.userDeletedCard ||
      entityType == SyncEntityTypes.userImageState) {
    final table = entityType == SyncEntityTypes.userImageState
        ? 'user_image_states'
        : 'user_card_states';
    final rows = await txn.query(
      table,
      columns: ['updated_at'],
      where: 'user_id = ? AND card_key = ?',
      whereArgs: [userId, cardKey],
      limit: 1,
    );
    return _updatedAtFromRows(rows);
  }

  final keyParts = (entityKey ?? '').split(':');
  if (keyParts.length != 2) {
    return null;
  }

  if (entityType == SyncEntityTypes.userElementVisibility) {
    final rows = await txn.query(
      'user_element_visibility_states',
      columns: ['updated_at'],
      where: 'user_id = ? AND card_key = ? AND element_key = ?',
      whereArgs: [userId, keyParts[0], keyParts[1]],
      limit: 1,
    );
    return _updatedAtFromRows(rows);
  }
  if (entityType == SyncEntityTypes.userTextOverride) {
    final rows = await txn.query(
      'user_text_overrides',
      columns: ['updated_at'],
      where: 'user_id = ? AND card_key = ? AND field_key = ?',
      whereArgs: [userId, keyParts[0], keyParts[1]],
      limit: 1,
    );
    return _updatedAtFromRows(rows);
  }
  if (entityType == SyncEntityTypes.userGroupRemoval) {
    final rows = await txn.query(
      'user_group_removals',
      columns: ['updated_at'],
      where: 'user_id = ? AND group_id = ? AND card_key = ?',
      whereArgs: [userId, keyParts[0], keyParts[1]],
      limit: 1,
    );
    return _updatedAtFromRows(rows);
  }
  return null;
}

Future<Map<String, Object?>?> _cardStateRow(
  Transaction txn, {
  required String userId,
  required String cardKey,
}) async {
  final rows = await txn.query(
    'user_card_states',
    where: 'user_id = ? AND card_key = ?',
    whereArgs: [userId, cardKey],
    limit: 1,
  );
  return rows.isEmpty ? null : rows.single;
}

Future<void> _clearResolvedQueue(
  Transaction txn, {
  required String userId,
  required String entityType,
  required String entityKey,
  required DateTime remoteUpdatedAt,
  DateTime? timestamp,
}) async {
  await txn.update(
    'sync_queue',
    {'status': 'synced', 'updated_at': iso(timestamp ?? DateTime.now())},
    where: '''
      user_id = ?
      AND entity_type = ?
      AND entity_key = ?
      AND status IN ('pending', 'failed', 'conflict')
      AND updated_at <= ?
    ''',
    whereArgs: [userId, entityType, entityKey, iso(remoteUpdatedAt)],
  );
}

Future<void> _updateEntitySyncStatus(
  DatabaseExecutor db, {
  required String userId,
  required String entityType,
  required String entityKey,
  required SyncStatus syncStatus,
}) async {
  if (entityType == SyncEntityTypes.userCardState ||
      entityType == SyncEntityTypes.userDeletedCard) {
    await db.update(
      'user_card_states',
      {'sync_status': syncStatus.value},
      where: 'user_id = ? AND card_key = ?',
      whereArgs: [userId, entityKey],
    );
    return;
  }
  if (entityType == SyncEntityTypes.userImageState) {
    await db.update(
      'user_image_states',
      {'sync_status': syncStatus.value},
      where: 'user_id = ? AND card_key = ?',
      whereArgs: [userId, entityKey],
    );
    return;
  }

  final parts = entityKey.split(':');
  if (parts.length != 2) {
    return;
  }
  if (entityType == SyncEntityTypes.userElementVisibility) {
    await db.update(
      'user_element_visibility_states',
      {'sync_status': syncStatus.value},
      where: 'user_id = ? AND card_key = ? AND element_key = ?',
      whereArgs: [userId, parts[0], parts[1]],
    );
    return;
  }
  if (entityType == SyncEntityTypes.userTextOverride) {
    await db.update(
      'user_text_overrides',
      {'sync_status': syncStatus.value},
      where: 'user_id = ? AND card_key = ? AND field_key = ?',
      whereArgs: [userId, parts[0], parts[1]],
    );
    return;
  }
  if (entityType == SyncEntityTypes.userGroupRemoval) {
    await db.update(
      'user_group_removals',
      {'sync_status': syncStatus.value},
      where: 'user_id = ? AND group_id = ? AND card_key = ?',
      whereArgs: [userId, parts[0], parts[1]],
    );
  }
}

DateTime? _updatedAtFromRows(List<Map<String, Object?>> rows) {
  if (rows.isEmpty) {
    return null;
  }
  return DateTime.parse(rows.single['updated_at']! as String).toUtc();
}

DateTime? _maxDateTime(DateTime? left, DateTime? right) {
  if (left == null) {
    return right;
  }
  if (right == null) {
    return left;
  }
  return left.isAfter(right) ? left : right;
}

int? _intValue(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return null;
}

DateTime? _dateValue(Object? value) {
  if (value is String && value.isNotEmpty) {
    return DateTime.parse(value).toUtc();
  }
  return null;
}

String _compositeKey(String left, String right) => '$left:$right';

String _lastSyncKey(String userId) => 'sync.last_successful_at.$userId';
