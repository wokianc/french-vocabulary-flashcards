import 'package:sqflite/sqflite.dart';

import '../models/models.dart';
import 'repository_base.dart';

final class ImageStateRepository extends RepositoryBase {
  ImageStateRepository(super.appDatabase);

  Future<void> setCurrentImageIndex({
    required String userId,
    required String cardKey,
    required int currentImageIndex,
    DateTime? updatedAt,
    SyncStatus syncStatus = SyncStatus.pending,
  }) async {
    if (currentImageIndex < 1 || currentImageIndex > 4) {
      throw RangeError.range(currentImageIndex, 1, 4, 'currentImageIndex');
    }
    final db = await database;
    await db.insert(
      'user_image_states',
      {
        'user_id': userId,
        'card_key': cardKey,
        'current_image_index': currentImageIndex,
        'updated_at': iso(updatedAt ?? DateTime.now()),
        'sync_status': syncStatus.value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int?> currentImageIndex({
    required String userId,
    required String cardKey,
  }) async {
    final db = await database;
    final rows = await db.query(
      'user_image_states',
      columns: ['current_image_index'],
      where: 'user_id = ? AND card_key = ?',
      whereArgs: [userId, cardKey],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return (rows.single['current_image_index']! as num).toInt();
  }
}
