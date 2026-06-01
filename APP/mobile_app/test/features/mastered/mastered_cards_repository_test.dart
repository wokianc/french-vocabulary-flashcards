import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/repositories/repositories.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late SqliteGroupRepository groups;
  late SyncQueueRepository syncQueue;

  setUp(() async {
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    groups = SqliteGroupRepository(appDatabase);
    syncQueue = SyncQueueRepository(appDatabase);
    await _seedMasteredCard(appDatabase);
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test('rerating a mastered card writes pending user state and sync queue',
      () async {
    final updatedAt = DateTime.utc(2026, 5, 13, 12);

    await groups.setCardFamiliarity(
      userId: 'local-user',
      cardKey: 'livre_fr',
      familiarity: 8,
      updatedAt: updatedAt,
    );

    final db = await appDatabase.open();
    final rows = await db.query(
      'user_card_states',
      where: 'user_id = ? AND card_key = ?',
      whereArgs: ['local-user', 'livre_fr'],
    );
    expect(rows.single['familiarity'], 8);
    expect(rows.single['is_mastered'], 0);
    expect(rows.single['is_deleted_global'], 0);
    expect(rows.single['sync_status'], 'pending');
    expect(rows.single['updated_at'], updatedAt.toIso8601String());
    expect(rows.single['last_studied_at'], updatedAt.toIso8601String());

    final pending = await syncQueue.pending(userId: 'local-user');
    expect(pending, hasLength(1));
    expect(pending.single.entityType, 'user_card_state');
    expect(pending.single.entityKey, 'livre_fr');
    final payload = pending.single.payload;
    expect(payload['card_key'], 'livre_fr');
    expect(payload['familiarity'], 8);
    expect(payload['is_mastered'], false);
  });
}

Future<void> _seedMasteredCard(AppDatabase appDatabase) async {
  final db = await appDatabase.open();
  const now = '2026-05-13T00:00:00.000Z';
  await db.insert('libraries', {
    'id': 'library',
    'version': 'test',
    'name': 'French Nouns',
    'created_at': now,
    'updated_at': now,
  });
  await db.insert('vocabulary_groups', {
    'id': 'daily',
    'library_id': 'library',
    'name': 'Daily',
    'sort_order': 1,
  });
  await db.insert('cards', {
    'card_key': 'livre_fr',
    'library_id': 'library',
    'word_type': 'noun',
    'french_word': 'livre',
    'zh_translation': '书',
    'en_translation': 'book',
    'concept_explanation': null,
    'initial_familiarity': 0,
    'archived': 0,
  });
  await db.insert('noun_details', {
    'card_key': 'livre_fr',
    'gender': 'm',
    'masc_singular': 'le livre',
    'masc_plural': 'les livres',
    'fem_singular': '',
    'fem_plural': '',
  });
  await db.insert('card_group_memberships', {
    'group_id': 'daily',
    'card_key': 'livre_fr',
    'sort_order': 1,
  });
  await db.insert('user_card_states', {
    'user_id': 'local-user',
    'card_key': 'livre_fr',
    'familiarity': 10,
    'is_mastered': 1,
    'is_deleted_global': 0,
    'last_studied_at': now,
    'updated_at': now,
    'sync_status': 'synced',
  });
}
