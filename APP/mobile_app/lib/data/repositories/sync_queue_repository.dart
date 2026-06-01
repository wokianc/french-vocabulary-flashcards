import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';

import '../models/models.dart';
import 'repository_base.dart';

final class SyncQueueItem {
  const SyncQueueItem({
    required this.id,
    required this.userId,
    required this.entityType,
    required this.entityKey,
    required this.operation,
    required this.payload,
    required this.status,
    required this.attemptCount,
    required this.lastError,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String userId;
  final String entityType;
  final String entityKey;
  final String operation;
  final JsonMap payload;
  final String status;
  final int attemptCount;
  final String? lastError;
  final DateTime createdAt;
  final DateTime updatedAt;
}

final class SyncQueueRepository extends RepositoryBase {
  SyncQueueRepository(super.appDatabase);

  Future<int> enqueue({
    required String userId,
    required String entityType,
    required String entityKey,
    required JsonMap payload,
    String operation = 'upsert',
    DateTime? timestamp,
  }) async {
    final db = await database;
    return upsertPendingSyncQueueItem(
      db,
      userId: userId,
      entityType: entityType,
      entityKey: entityKey,
      payload: payload,
      operation: operation,
      timestamp: timestamp,
    );
  }

  Future<List<SyncQueueItem>> pending({
    required String userId,
    int limit = 100,
  }) async {
    final db = await database;
    final rows = await db.query(
      'sync_queue',
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, 'pending'],
      orderBy: 'updated_at ASC, id ASC',
      limit: limit,
    );
    return rows.map(_queueItemFromRow).toList(growable: false);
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

  Future<void> markSynced(List<int> ids, {DateTime? timestamp}) async {
    if (ids.isEmpty) {
      return;
    }
    final db = await database;
    final now = iso(timestamp ?? DateTime.now());
    final batch = db.batch();
    for (final id in ids) {
      batch.update(
        'sync_queue',
        {
          'status': 'synced',
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> markSyncedByEntity({
    required String userId,
    required String entityType,
    required String entityKey,
    DateTime? remoteUpdatedAt,
    DateTime? timestamp,
  }) async {
    final db = await database;
    final now = iso(timestamp ?? DateTime.now());
    final whereParts = <String>[
      'user_id = ?',
      'entity_type = ?',
      'entity_key = ?',
      "status IN ('pending', 'failed', 'conflict')",
    ];
    final whereArgs = <Object?>[userId, entityType, entityKey];
    if (remoteUpdatedAt != null) {
      whereParts.add('updated_at <= ?');
      whereArgs.add(iso(remoteUpdatedAt));
    }
    await db.update(
      'sync_queue',
      {
        'status': 'synced',
        'updated_at': now,
      },
      where: whereParts.join(' AND '),
      whereArgs: whereArgs,
    );
  }

  Future<void> markConflict({
    required int id,
    required String error,
  }) async {
    final db = await database;
    await db.rawUpdate(
      '''
      UPDATE sync_queue
      SET status = 'conflict',
          attempt_count = attempt_count + 1,
          last_error = ?
      WHERE id = ?
      ''',
      [error, id],
    );
  }

  Future<void> markFailed({
    required int id,
    required String error,
  }) async {
    final db = await database;
    await db.rawUpdate(
      '''
      UPDATE sync_queue
      SET status = 'failed',
          attempt_count = attempt_count + 1,
          last_error = ?
      WHERE id = ?
      ''',
      [error, id],
    );
  }

  Future<void> recordAttemptFailure({
    required List<int> ids,
    required String error,
  }) async {
    if (ids.isEmpty) {
      return;
    }
    final db = await database;
    final batch = db.batch();
    for (final id in ids) {
      batch.rawUpdate(
        '''
        UPDATE sync_queue
        SET attempt_count = attempt_count + 1,
            last_error = ?
        WHERE id = ? AND status = 'pending'
        ''',
        [error, id],
      );
    }
    await batch.commit(noResult: true);
  }
}

Future<int> upsertPendingSyncQueueItem(
  DatabaseExecutor db, {
  required String userId,
  required String entityType,
  required String entityKey,
  required JsonMap payload,
  String operation = 'upsert',
  DateTime? timestamp,
}) async {
  final now = iso(timestamp ?? DateTime.now());
  final existing = await db.query(
    'sync_queue',
    columns: ['id'],
    where: '''
      user_id = ?
      AND entity_type = ?
      AND entity_key = ?
      AND status = 'pending'
    ''',
    whereArgs: [userId, entityType, entityKey],
    orderBy: 'updated_at DESC, id DESC',
    limit: 1,
  );
  if (existing.isNotEmpty) {
    final id = (existing.single['id']! as num).toInt();
    await db.update(
      'sync_queue',
      {
        'operation': operation,
        'payload_json': jsonEncode(payload),
        'attempt_count': 0,
        'last_error': null,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    return id;
  }
  return db.insert(
    'sync_queue',
    {
      'user_id': userId,
      'entity_type': entityType,
      'entity_key': entityKey,
      'operation': operation,
      'payload_json': jsonEncode(payload),
      'status': 'pending',
      'attempt_count': 0,
      'last_error': null,
      'created_at': now,
      'updated_at': now,
    },
  );
}

SyncQueueItem _queueItemFromRow(Map<String, Object?> row) {
  return SyncQueueItem(
    id: (row['id']! as num).toInt(),
    userId: row['user_id']! as String,
    entityType: row['entity_type']! as String,
    entityKey: row['entity_key']! as String,
    operation: row['operation']! as String,
    payload: _decodePayload(row['payload_json']! as String),
    status: row['status']! as String,
    attemptCount: (row['attempt_count']! as num).toInt(),
    lastError: row['last_error'] as String?,
    createdAt: DateTime.parse(row['created_at']! as String).toUtc(),
    updatedAt: DateTime.parse(row['updated_at']! as String).toUtc(),
  );
}

JsonMap _decodePayload(String value) {
  final decoded = jsonDecode(value);
  if (decoded is! Map<Object?, Object?>) {
    throw const FormatException('sync_queue payload_json must be an object.');
  }
  return {
    for (final entry in decoded.entries)
      _stringPayloadKey(entry.key): entry.value,
  };
}

String _stringPayloadKey(Object? key) {
  if (key is String) {
    return key;
  }
  throw const FormatException('sync_queue payload keys must be strings.');
}
