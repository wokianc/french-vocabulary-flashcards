import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common/sqlite_api.dart';

const int appDatabaseVersion = 2;

final class AppDatabase {
  AppDatabase({DatabaseFactory? databaseFactory, String? databasePath})
      : _databaseFactory = databaseFactory,
        _databasePath = databasePath;

  final DatabaseFactory? _databaseFactory;
  final String? _databasePath;
  Database? _database;

  Future<Database> open() async {
    final existing = _database;
    if (existing != null) {
      return existing;
    }
    final resolvedPath = _databasePath ??
        path.join(
          await sqflite.getDatabasesPath(),
          'french_vocab_mobile.sqlite',
        );
    final opened = await openAppDatabase(
      resolvedPath,
      databaseFactory: _databaseFactory,
    );
    _database = opened;
    return opened;
  }

  Future<void> close() async {
    final existing = _database;
    _database = null;
    await existing?.close();
  }
}

Future<Database> openAppDatabase(
  String path, {
  DatabaseFactory? databaseFactory,
}) {
  final factory = databaseFactory ?? sqflite.databaseFactory;
  return factory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: appDatabaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await createAppSchema(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        await migrateAppSchema(db, oldVersion, newVersion);
      },
    ),
  );
}

Future<void> migrateAppSchema(
  DatabaseExecutor db,
  int oldVersion,
  int newVersion,
) async {
  if (oldVersion >= newVersion) {
    return;
  }
  if (oldVersion == 0) {
    await createAppSchema(db);
    return;
  }
  if (oldVersion < 2 && newVersion >= 2) {
    await dedupePendingSyncQueue(db);
    await createAppIndexes(db);
  }
}

Future<void> createAppSchema(
  DatabaseExecutor db, {
  bool createIndexes = true,
}) async {
  await db.execute('''
CREATE TABLE libraries (
  id TEXT PRIMARY KEY,
  version TEXT NOT NULL,
  name TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');
  await db.execute('''
CREATE TABLE vocabulary_groups (
  id TEXT PRIMARY KEY,
  library_id TEXT NOT NULL,
  name TEXT NOT NULL,
  sort_order INTEGER NOT NULL,
  FOREIGN KEY (library_id) REFERENCES libraries(id) ON DELETE CASCADE
)
''');
  await db.execute('''
CREATE TABLE cards (
  card_key TEXT PRIMARY KEY,
  library_id TEXT NOT NULL,
  word_type TEXT NOT NULL,
  french_word TEXT NOT NULL,
  zh_translation TEXT,
  en_translation TEXT,
  concept_explanation TEXT,
  initial_familiarity INTEGER NOT NULL CHECK(initial_familiarity >= 0 AND initial_familiarity <= 10),
  archived INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (library_id) REFERENCES libraries(id) ON DELETE CASCADE
)
''');
  await db.execute('''
CREATE TABLE noun_details (
  card_key TEXT PRIMARY KEY,
  gender TEXT NOT NULL CHECK(gender IN ('m', 'f', 'mf')),
  masc_singular TEXT NOT NULL,
  masc_plural TEXT NOT NULL,
  fem_singular TEXT NOT NULL,
  fem_plural TEXT NOT NULL,
  FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE
)
''');
  await db.execute('''
CREATE TABLE examples (
  id TEXT PRIMARY KEY,
  card_key TEXT NOT NULL,
  example_index INTEGER NOT NULL CHECK(example_index IN (1, 2)),
  fr TEXT,
  zh TEXT,
  en TEXT,
  audio_asset_id TEXT,
  FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE,
  UNIQUE(card_key, example_index)
)
''');
  await db.execute('''
CREATE TABLE media_assets (
  id TEXT PRIMARY KEY,
  card_key TEXT NOT NULL,
  type TEXT NOT NULL CHECK(type IN ('image', 'word_audio', 'example_audio')),
  asset_index INTEGER,
  local_path TEXT NOT NULL,
  remote_path TEXT,
  sha256 TEXT,
  mime_type TEXT,
  size_bytes INTEGER NOT NULL DEFAULT 0,
  is_missing INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE
)
''');
  await db.execute('''
CREATE TABLE card_group_memberships (
  group_id TEXT NOT NULL,
  card_key TEXT NOT NULL,
  sort_order INTEGER NOT NULL,
  PRIMARY KEY(group_id, card_key),
  FOREIGN KEY (group_id) REFERENCES vocabulary_groups(id) ON DELETE CASCADE,
  FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE
)
''');
  await db.execute('''
CREATE TABLE user_card_states (
  user_id TEXT NOT NULL,
  card_key TEXT NOT NULL,
  familiarity INTEGER NOT NULL CHECK(familiarity >= 0 AND familiarity <= 10),
  is_mastered INTEGER NOT NULL,
  is_deleted_global INTEGER NOT NULL DEFAULT 0,
  last_studied_at TEXT,
  updated_at TEXT NOT NULL,
  sync_status TEXT NOT NULL CHECK(sync_status IN ('pending', 'synced', 'conflict')),
  PRIMARY KEY(user_id, card_key)
)
''');
  await db.execute('''
CREATE TABLE user_group_removals (
  user_id TEXT NOT NULL,
  group_id TEXT NOT NULL,
  card_key TEXT NOT NULL,
  is_removed INTEGER NOT NULL,
  updated_at TEXT NOT NULL,
  sync_status TEXT NOT NULL DEFAULT 'pending',
  PRIMARY KEY(user_id, group_id, card_key)
)
''');
  await db.execute('''
CREATE TABLE user_element_visibility_states (
  user_id TEXT NOT NULL,
  card_key TEXT NOT NULL,
  element_key TEXT NOT NULL,
  is_visible INTEGER NOT NULL,
  updated_at TEXT NOT NULL,
  sync_status TEXT NOT NULL DEFAULT 'pending',
  PRIMARY KEY(user_id, card_key, element_key)
)
''');
  await db.execute('''
CREATE TABLE user_image_states (
  user_id TEXT NOT NULL,
  card_key TEXT NOT NULL,
  current_image_index INTEGER NOT NULL,
  updated_at TEXT NOT NULL,
  sync_status TEXT NOT NULL DEFAULT 'pending',
  PRIMARY KEY(user_id, card_key)
)
''');
  await db.execute('''
CREATE TABLE user_text_overrides (
  user_id TEXT NOT NULL,
  card_key TEXT NOT NULL,
  field_key TEXT NOT NULL,
  override_text TEXT,
  updated_at TEXT NOT NULL,
  sync_status TEXT NOT NULL DEFAULT 'pending',
  PRIMARY KEY(user_id, card_key, field_key)
)
''');
  await db.execute('''
CREATE TABLE sync_queue (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_key TEXT NOT NULL,
  operation TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  status TEXT NOT NULL,
  attempt_count INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');
  await db.execute('''
CREATE TABLE server_sessions (
  user_id TEXT PRIMARY KEY,
  device_id TEXT NOT NULL,
  server_base_url TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  last_successful_connection_at TEXT,
  is_locked INTEGER NOT NULL DEFAULT 0,
  secure_token_ref TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
)
''');
  await db.execute('''
CREATE TABLE app_settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  value_type TEXT,
  updated_at TEXT
)
''');
  if (createIndexes) {
    await createAppIndexes(db);
  }
}

Future<void> createAppIndexes(DatabaseExecutor db) async {
  await db.execute('''
CREATE UNIQUE INDEX IF NOT EXISTS idx_sync_queue_pending_entity
ON sync_queue(user_id, entity_type, entity_key)
WHERE status = 'pending'
''');
  await db.execute('''
CREATE INDEX IF NOT EXISTS idx_sync_queue_pending_order
ON sync_queue(user_id, status, updated_at, id)
''');
  await db.execute('''
CREATE INDEX IF NOT EXISTS idx_card_group_memberships_group_sort
ON card_group_memberships(group_id, sort_order, card_key)
''');
  await db.execute('''
CREATE INDEX IF NOT EXISTS idx_examples_card_index
ON examples(card_key, example_index)
''');
  await db.execute('''
CREATE INDEX IF NOT EXISTS idx_media_assets_card_type_index
ON media_assets(card_key, type, asset_index)
''');
  await db.execute('''
CREATE INDEX IF NOT EXISTS idx_user_card_states_user_sync
ON user_card_states(user_id, sync_status, updated_at)
''');
  await db.execute('''
CREATE INDEX IF NOT EXISTS idx_user_group_removals_user_group
ON user_group_removals(user_id, group_id, card_key)
''');
}

Future<void> dedupePendingSyncQueue(DatabaseExecutor db) async {
  final rows = await db.query(
    'sync_queue',
    columns: ['id', 'user_id', 'entity_type', 'entity_key'],
    where: "status = 'pending'",
    orderBy: 'user_id ASC, entity_type ASC, entity_key ASC, '
        'updated_at DESC, id DESC',
  );
  final seen = <String>{};
  final supersededIds = <int>[];
  for (final row in rows) {
    final key = '${row['user_id']}::${row['entity_type']}::'
        '${row['entity_key']}';
    if (seen.add(key)) {
      continue;
    }
    supersededIds.add((row['id']! as num).toInt());
  }
  if (supersededIds.isEmpty) {
    return;
  }
  final batch = db.batch();
  for (final id in supersededIds) {
    batch.update(
      'sync_queue',
      {
        'status': 'superseded',
        'last_error': 'superseded by newer local change',
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }
  await batch.commit(noResult: true);
}
