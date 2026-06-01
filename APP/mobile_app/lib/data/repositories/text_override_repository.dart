import 'package:sqflite/sqflite.dart';

import '../models/models.dart';
import 'repository_base.dart';

final class TextOverrideRepository extends RepositoryBase {
  TextOverrideRepository(super.appDatabase);

  Future<void> setOverride({
    required String userId,
    required String cardKey,
    required String fieldKey,
    required String? overrideText,
    DateTime? updatedAt,
    SyncStatus syncStatus = SyncStatus.pending,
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
        'sync_status': syncStatus.value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, String?>> overridesForCard({
    required String userId,
    required String cardKey,
  }) async {
    final db = await database;
    final rows = await db.query(
      'user_text_overrides',
      columns: ['field_key', 'override_text'],
      where: 'user_id = ? AND card_key = ?',
      whereArgs: [userId, cardKey],
    );
    return {
      for (final row in rows)
        row['field_key']! as String: row['override_text'] as String?,
    };
  }
}
