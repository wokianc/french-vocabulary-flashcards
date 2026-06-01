import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<AppDatabase> createSeededMobileDatabase() async {
  final appDatabase = AppDatabase(
    databaseFactory: databaseFactoryFfi,
    databasePath: inMemoryDatabasePath,
  );
  final db = await appDatabase.open();
  const now = '2026-05-13T00:00:00.000Z';

  await db.insert('libraries', {
    'id': 'library',
    'version': '20260513',
    'name': 'French Nouns',
    'created_at': now,
    'updated_at': now,
  });
  await db.insert('vocabulary_groups', {
    'id': 'daily-core',
    'library_id': 'library',
    'name': 'Daily Core',
    'sort_order': 1,
  });
  await db.insert('cards', {
    'card_key': 'chat_fr',
    'library_id': 'library',
    'word_type': 'noun',
    'french_word': 'chat',
    'zh_translation': 'cat zh',
    'en_translation': 'cat',
    'concept_explanation': 'A small domesticated feline noun.',
    'initial_familiarity': 2,
    'archived': 0,
  });
  await db.insert('noun_details', {
    'card_key': 'chat_fr',
    'gender': 'm',
    'masc_singular': 'chat',
    'masc_plural': 'chats',
    'fem_singular': 'chatte',
    'fem_plural': 'chattes',
  });
  await db.insert('examples', {
    'id': 'chat_fr:1',
    'card_key': 'chat_fr',
    'example_index': 1,
    'fr': 'Le chat dort.',
    'zh': 'A black cat zh.',
    'en': 'The cat sleeps.',
  });
  await db.insert('examples', {
    'id': 'chat_fr:2',
    'card_key': 'chat_fr',
    'example_index': 2,
    'fr': 'Un chat noir.',
    'zh': 'A black cat zh.',
    'en': 'A black cat.',
  });
  await db.insert('card_group_memberships', {
    'group_id': 'daily-core',
    'card_key': 'chat_fr',
    'sort_order': 1,
  });
  await db.insert('cards', {
    'card_key': 'souris_fr',
    'library_id': 'library',
    'word_type': 'noun',
    'french_word': 'souris',
    'zh_translation': 'mouse zh',
    'en_translation': 'mouse',
    'concept_explanation': 'A small feminine animal noun.',
    'initial_familiarity': 10,
    'archived': 0,
  });
  await db.insert('noun_details', {
    'card_key': 'souris_fr',
    'gender': 'f',
    'masc_singular': '0',
    'masc_plural': '0',
    'fem_singular': 'souris',
    'fem_plural': 'souris',
  });
  await db.insert('card_group_memberships', {
    'group_id': 'daily-core',
    'card_key': 'souris_fr',
    'sort_order': 2,
  });

  return appDatabase;
}
