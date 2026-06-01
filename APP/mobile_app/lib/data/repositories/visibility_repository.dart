import 'package:sqflite/sqflite.dart';

import '../models/models.dart';
import 'repository_base.dart';

final class VisibilityRepository extends RepositoryBase {
  VisibilityRepository(super.appDatabase);

  Future<void> setVisibility({
    required String userId,
    required String cardKey,
    required String elementKey,
    required bool isVisible,
    DateTime? updatedAt,
    SyncStatus syncStatus = SyncStatus.pending,
  }) async {
    ElementKeys.requireAccepted(elementKey);
    final db = await database;
    await db.insert(
      'user_element_visibility_states',
      {
        'user_id': userId,
        'card_key': cardKey,
        'element_key': elementKey,
        'is_visible': boolToInt(isVisible),
        'updated_at': iso(updatedAt ?? DateTime.now()),
        'sync_status': syncStatus.value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, bool>> visibilityForCard({
    required String userId,
    required String cardKey,
  }) async {
    final db = await database;
    final rows = await db.query(
      'user_element_visibility_states',
      columns: ['element_key', 'is_visible'],
      where: 'user_id = ? AND card_key = ?',
      whereArgs: [userId, cardKey],
    );
    return {
      for (final row in rows)
        row['element_key']! as String: intToBool(row['is_visible']),
    };
  }
}
