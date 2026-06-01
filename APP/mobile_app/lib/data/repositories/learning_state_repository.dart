import 'package:sqflite/sqflite.dart';

import '../models/models.dart';
import 'repository_base.dart';

final class LearningStateRepository extends RepositoryBase {
  LearningStateRepository(super.appDatabase);

  Future<void> ensureInitialStatesForLibrary({
    required String userId,
    required String libraryId,
    DateTime? now,
  }) async {
    final db = await database;
    final timestamp = iso(now ?? DateTime.now());
    final rows = await db.query(
      'cards',
      columns: ['card_key', 'initial_familiarity'],
      where: 'library_id = ? AND archived = 0',
      whereArgs: [libraryId],
    );
    for (final row in rows) {
      final familiarity = (row['initial_familiarity']! as num).toInt();
      await db.insert(
        'user_card_states',
        {
          'user_id': userId,
          'card_key': row['card_key'],
          'familiarity': familiarity,
          'is_mastered': boolToInt(familiarity == 10),
          'is_deleted_global': 0,
          'last_studied_at': null,
          'updated_at': timestamp,
          'sync_status': SyncStatus.synced.value,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  Future<void> setCardState({
    required String userId,
    required String cardKey,
    required int familiarity,
    DateTime? updatedAt,
    SyncStatus syncStatus = SyncStatus.pending,
  }) async {
    await upsertCardState(
      UserCardState(
        userId: userId,
        cardKey: cardKey,
        familiarity: familiarity,
        isMastered: familiarity == 10,
        isDeletedGlobal: false,
        lastStudiedAt: null,
        updatedAt: updatedAt ?? DateTime.now().toUtc(),
        syncStatus: syncStatus,
      ),
    );
  }

  Future<void> markDeletedGlobal({
    required String userId,
    required String cardKey,
    required bool isDeleted,
    DateTime? updatedAt,
  }) async {
    final existing = await getCardState(userId: userId, cardKey: cardKey);
    await upsertCardState(
      UserCardState(
        userId: userId,
        cardKey: cardKey,
        familiarity: existing?.familiarity ?? 0,
        isMastered: existing?.isMastered ?? false,
        isDeletedGlobal: isDeleted,
        lastStudiedAt: existing?.lastStudiedAt,
        updatedAt: updatedAt ?? DateTime.now().toUtc(),
        syncStatus: SyncStatus.pending,
      ),
    );
  }

  Future<void> setGroupRemoval({
    required String userId,
    required String groupId,
    required String cardKey,
    required bool isRemoved,
    DateTime? updatedAt,
  }) async {
    final db = await database;
    if (!isRemoved) {
      await db.delete(
        'user_group_removals',
        where: 'user_id = ? AND group_id = ? AND card_key = ?',
        whereArgs: [userId, groupId, cardKey],
      );
      return;
    }
    await db.insert(
      'user_group_removals',
      {
        'user_id': userId,
        'group_id': groupId,
        'card_key': cardKey,
        'is_removed': 1,
        'updated_at': iso(updatedAt ?? DateTime.now()),
        'sync_status': SyncStatus.pending.value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertCardState(UserCardState state) async {
    final db = await database;
    await db.insert(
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
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<UserCardState?> getCardState({
    required String userId,
    required String cardKey,
  }) async {
    final db = await database;
    final rows = await db.query(
      'user_card_states',
      where: 'user_id = ? AND card_key = ?',
      whereArgs: [userId, cardKey],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return UserCardState.fromJson(Map<String, Object?>.from(rows.single));
  }

  Future<void> upsertTextOverride({
    required String userId,
    required String cardKey,
    required String fieldKey,
    required String? overrideText,
    DateTime? updatedAt,
  }) async {
    EditableFieldKeys.requireAllowed(fieldKey);
    final db = await database;
    await db.insert(
      'user_text_overrides',
      {
        'user_id': userId,
        'card_key': cardKey,
        'field_key': fieldKey,
        'override_text': overrideText,
        'updated_at': iso(updatedAt ?? DateTime.now()),
        'sync_status': SyncStatus.pending.value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> getTextOverride({
    required String userId,
    required String cardKey,
    required String fieldKey,
  }) async {
    final db = await database;
    final rows = await db.query(
      'user_text_overrides',
      columns: ['override_text'],
      where: 'user_id = ? AND card_key = ? AND field_key = ?',
      whereArgs: [userId, cardKey, fieldKey],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return rows.single['override_text'] as String?;
  }
}
