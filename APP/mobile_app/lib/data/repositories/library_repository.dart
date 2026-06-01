import 'package:sqflite/sqflite.dart';

import '../models/content_models.dart' as model;
import 'repository_base.dart';

final class LibraryRepository extends RepositoryBase {
  LibraryRepository(super.appDatabase);

  Future<void> importBundle(model.LocalLibraryBundle bundle) async {
    final db = await database;
    final cardKeys = bundle.cards.map((card) => card.cardKey).toSet();
    await db.transaction((txn) async {
      await txn.rawInsert(
        '''
        INSERT INTO libraries (id, version, name, created_at, updated_at)
        VALUES (?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
          version = excluded.version,
          name = excluded.name,
          updated_at = excluded.updated_at
        ''',
        [
          bundle.library.id,
          bundle.library.version,
          bundle.library.name,
          iso(bundle.library.createdAt),
          iso(bundle.library.updatedAt),
        ],
      );

      if (cardKeys.isEmpty) {
        await txn.update(
          'cards',
          {'archived': 1},
          where: 'library_id = ?',
          whereArgs: [bundle.library.id],
        );
      } else {
        await txn.update(
          'cards',
          {'archived': 1},
          where:
              'library_id = ? AND card_key NOT IN (${List.filled(cardKeys.length, '?').join(', ')})',
          whereArgs: [bundle.library.id, ...cardKeys],
        );
      }

      final groupIds = bundle.groups.map((group) => group.id).toSet();
      if (groupIds.isEmpty) {
        await txn.delete(
          'vocabulary_groups',
          where: 'library_id = ?',
          whereArgs: [bundle.library.id],
        );
      } else {
        await txn.delete(
          'vocabulary_groups',
          where:
              'library_id = ? AND id NOT IN (${List.filled(groupIds.length, '?').join(', ')})',
          whereArgs: [bundle.library.id, ...groupIds],
        );
      }

      for (final group in bundle.groups) {
        await txn.insert(
          'vocabulary_groups',
          group.toJson(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.delete(
          'card_group_memberships',
          where: 'group_id = ?',
          whereArgs: [group.id],
        );
      }

      for (final card in bundle.cards) {
        final cardJson = card.toJson();
        cardJson['archived'] = 0;
        await txn.insert(
          'cards',
          cardJson,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.delete(
          'examples',
          where: 'card_key = ?',
          whereArgs: [card.cardKey],
        );
        await txn.delete(
          'media_assets',
          where: 'card_key = ?',
          whereArgs: [card.cardKey],
        );
      }

      for (final details in bundle.nounDetails) {
        await txn.insert(
          'noun_details',
          details.toJson(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final example in bundle.examples) {
        await txn.insert(
          'examples',
          example.toJson(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final asset in bundle.mediaAssets) {
        final json = asset.toJson();
        json['asset_index'] = json.remove('index');
        json['is_missing'] = asset.isMissing ? 1 : 0;
        await txn.insert(
          'media_assets',
          json,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final membership in bundle.memberships) {
        await txn.insert(
          'card_group_memberships',
          membership.toJson(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<model.Library?> activeLibrary() async {
    final db = await database;
    final rows = await db.query(
      'libraries',
      orderBy: 'updated_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return model.Library.fromJson(Map<String, Object?>.from(rows.single));
  }

  Future<model.Card?> getCard(String cardKey) async {
    final db = await database;
    final rows = await db.query(
      'cards',
      where: 'card_key = ?',
      whereArgs: [cardKey],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return model.Card.fromJson(Map<String, Object?>.from(rows.single));
  }

  Future<List<Map<String, Object?>>> listCards() async {
    final db = await database;
    return db.query('cards', orderBy: 'card_key');
  }

  Future<List<Map<String, Object?>>> listMediaAssets(String cardKey) async {
    final db = await database;
    return db.query(
      'media_assets',
      where: 'card_key = ?',
      whereArgs: [cardKey],
      orderBy: 'type, asset_index',
    );
  }
}
