import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as model;
import 'package:french_vocab_mobile/data/repositories/repositories.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late LibraryRepository libraries;
  late SqliteGroupRepository groups;
  late CardRepository cards;
  late LearningStateRepository learning;
  late TextOverrideRepository overrides;
  late SyncQueueRepository syncQueue;

  setUp(() {
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    libraries = LibraryRepository(appDatabase);
    groups = SqliteGroupRepository(appDatabase);
    cards = CardRepository(appDatabase);
    learning = LearningStateRepository(appDatabase);
    overrides = TextOverrideRepository(appDatabase);
    syncQueue = SyncQueueRepository(appDatabase);
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test('creates the required M02 local SQLite tables', () async {
    final db = await appDatabase.open();
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final tableNames = rows.map((row) => row['name']).toSet();

    expect(
      tableNames,
      containsAll({
        'libraries',
        'vocabulary_groups',
        'cards',
        'noun_details',
        'examples',
        'media_assets',
        'card_group_memberships',
        'user_card_states',
        'user_group_removals',
        'user_element_visibility_states',
        'user_image_states',
        'user_text_overrides',
        'sync_queue',
        'server_sessions',
        'app_settings',
      }),
    );
  });

  test('schema migration hook keeps current schema intact', () async {
    final db = await appDatabase.open();
    await migrateAppSchema(db, appDatabaseVersion, appDatabaseVersion);

    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'libraries'",
    );

    expect(rows, hasLength(1));
  });

  test('v2 migration adds sync and lookup indexes', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    await createAppSchema(db, createIndexes: false);
    await migrateAppSchema(db, 1, 2);

    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index'",
    );
    final indexNames = rows.map((row) => row['name']).toSet();

    expect(
      indexNames,
      containsAll({
        'idx_sync_queue_pending_entity',
        'idx_sync_queue_pending_order',
        'idx_card_group_memberships_group_sort',
        'idx_examples_card_index',
        'idx_media_assets_card_type_index',
        'idx_user_card_states_user_sync',
      }),
    );
  });

  test('imports a mock library bundle into SQLite', () async {
    await libraries.importBundle(_bundle(version: 'v1'));

    final active = await libraries.activeLibrary();
    final animalGroups = await groups.listByLibrary('default');
    final chat = await cards.getCard('chat_fr');
    final examples = await cards.examplesForCard('chat_fr');
    final media = await cards.mediaForCard('chat_fr');

    expect(active?.version, 'v1');
    expect(animalGroups.map((group) => group.id), ['animals', 'favorites']);
    expect(chat?.card.frenchWord, 'chat');
    expect(chat?.nounDetails.gender, model.Gender.masculine);
    expect(examples.single.fr, 'Le chat dort.');
    expect(media.single.localPath, 'assets/images/chat.jpg');
  });

  test('loads card details, examples, and media in batches', () async {
    await libraries.importBundle(_bundle(version: 'v1'));

    final details = await cards.cardsWithDetails([
      'chat_fr',
      'chien_fr',
      'chat_fr',
    ]);
    final examples = await cards.examplesForCards(details.keys);
    final media = await cards.mediaForCards(details.keys);

    expect(details.keys, containsAll(<String>['chat_fr', 'chien_fr']));
    expect(details['chat_fr']?.card.frenchWord, 'chat');
    expect(details['chien_fr']?.nounDetails.mascPlural, 'des chiens');
    expect(examples['chat_fr']?.single.fr, 'Le chat dort.');
    expect(examples['chien_fr'], isEmpty);
    expect(media['chat_fr']?.single.localPath, 'assets/images/chat.jpg');
    expect(media['chien_fr'], isEmpty);
  });

  test('re-import keeps user state and archives missing cards', () async {
    await libraries.importBundle(_bundle(version: 'v1'));
    await learning.setCardState(
      userId: 'user-1',
      cardKey: 'chien_fr',
      familiarity: 8,
      updatedAt: DateTime.utc(2026, 5, 13, 1),
    );
    await overrides.setOverride(
      userId: 'user-1',
      cardKey: 'chien_fr',
      fieldKey: model.EditableFieldKeys.zhTranslation,
      overrideText: '狗狗',
      updatedAt: DateTime.utc(2026, 5, 13, 1),
    );

    await libraries.importBundle(
      _bundle(
        version: 'v2',
        cards: const ['chat_fr'],
        chatWord: 'chat updated',
      ),
    );

    final chienState = await learning.getCardState(
      userId: 'user-1',
      cardKey: 'chien_fr',
    );
    final chien = await cards.getCard('chien_fr');
    final chienOverrides = await overrides.overridesForCard(
      userId: 'user-1',
      cardKey: 'chien_fr',
    );
    final chat = await cards.getCard('chat_fr');

    expect(chienState?.familiarity, 8);
    expect(chien?.card.archived, isTrue);
    expect(chienOverrides[model.EditableFieldKeys.zhTranslation], '狗狗');
    expect(chat?.card.frenchWord, 'chat updated');
  });

  test('progress excludes global deletes and group removals', () async {
    await libraries.importBundle(_bundle(version: 'v1'));
    await learning.setCardState(
      userId: 'user-1',
      cardKey: 'chat_fr',
      familiarity: 5,
    );
    await learning.setCardState(
      userId: 'user-1',
      cardKey: 'chien_fr',
      familiarity: 10,
    );

    final initial = await groups.progressForGroup(
      userId: 'user-1',
      groupId: 'animals',
    );
    expect(initial.visibleCardCount, 2);
    expect(initial.displayPercent, '75.0%');

    await learning.markDeletedGlobal(
      userId: 'user-1',
      cardKey: 'chien_fr',
      isDeleted: true,
    );
    final afterDelete = await groups.progressForGroup(
      userId: 'user-1',
      groupId: 'animals',
    );
    expect(afterDelete.visibleCardCount, 1);
    expect(afterDelete.displayPercent, '50.0%');

    await learning.setGroupRemoval(
      userId: 'user-1',
      groupId: 'animals',
      cardKey: 'chat_fr',
      isRemoved: true,
    );
    final afterRemoval = await groups.progressForGroup(
      userId: 'user-1',
      groupId: 'animals',
    );
    expect(afterRemoval.visibleCardCount, 0);
    expect(afterRemoval.displayPercent, '0.0%');

    final favoriteProgress = await groups.progressForGroup(
      userId: 'user-1',
      groupId: 'favorites',
    );
    expect(favoriteProgress.visibleCardCount, 1);
    expect(favoriteProgress.displayPercent, '50.0%');
  });

  test('validates fixed contract values and persists pending sync queue',
      () async {
    await libraries.importBundle(_bundle(version: 'v1'));

    expect(
      () => model.NounDetails.fromJson({
        'card_key': 'chat_fr',
        'gender': 'x',
      }),
      throwsFormatException,
    );

    final id = await syncQueue.enqueue(
      userId: 'user-1',
      entityType: 'user_card_state',
      entityKey: 'chat_fr',
      payload: {
        'card_key': 'chat_fr',
        'familiarity': 4,
        'updated_at': '2026-05-13T00:00:00Z',
      },
    );
    final pending = await syncQueue.pending(userId: 'user-1');

    expect(pending.single.id, id);
    expect(pending.single.payload['familiarity'], 4);

    final updatedId = await syncQueue.enqueue(
      userId: 'user-1',
      entityType: 'user_card_state',
      entityKey: 'chat_fr',
      payload: {
        'card_key': 'chat_fr',
        'familiarity': 8,
        'updated_at': '2026-05-13T00:05:00Z',
      },
      timestamp: DateTime.utc(2026, 5, 13, 0, 5),
    );
    final coalesced = await syncQueue.pending(userId: 'user-1');

    expect(updatedId, id);
    expect(coalesced, hasLength(1));
    expect(coalesced.single.payload['familiarity'], 8);
  });
}

LocalLibraryBundle _bundle({
  required String version,
  List<String> cards = const ['chat_fr', 'chien_fr'],
  String chatWord = 'chat',
}) {
  final now = DateTime.utc(2026, 5, 13);
  final cardSet = cards.toSet();
  final contentCards = <model.Card>[
    if (cardSet.contains('chat_fr'))
      model.Card(
        cardKey: 'chat_fr',
        libraryId: 'default',
        wordType: 'noun',
        frenchWord: chatWord,
        zhTranslation: '猫',
        enTranslation: 'cat',
        conceptExplanation: 'A small domestic animal.',
        initialFamiliarity: 0,
        archived: false,
      ),
    if (cardSet.contains('chien_fr'))
      model.Card(
        cardKey: 'chien_fr',
        libraryId: 'default',
        wordType: 'noun',
        frenchWord: 'chien',
        zhTranslation: '狗',
        enTranslation: 'dog',
        conceptExplanation: 'A domestic animal.',
        initialFamiliarity: 0,
        archived: false,
      ),
  ];
  return LocalLibraryBundle(
    library: model.Library(
      id: 'default',
      version: version,
      name: 'Default French Library',
      createdAt: now,
      updatedAt: now,
    ),
    groups: [
      model.VocabularyGroup(
        id: 'animals',
        libraryId: 'default',
        name: 'Animals',
        sortOrder: 1,
      ),
      model.VocabularyGroup(
        id: 'favorites',
        libraryId: 'default',
        name: 'Favorites',
        sortOrder: 2,
      ),
    ],
    cards: contentCards,
    nounDetails: [
      if (cardSet.contains('chat_fr'))
        model.NounDetails(
          cardKey: 'chat_fr',
          gender: model.Gender.masculine,
          mascSingular: 'un chat',
          mascPlural: 'des chats',
          femSingular: '0',
          femPlural: '0',
        ),
      if (cardSet.contains('chien_fr'))
        model.NounDetails(
          cardKey: 'chien_fr',
          gender: model.Gender.masculine,
          mascSingular: 'un chien',
          mascPlural: 'des chiens',
          femSingular: 'une chienne',
          femPlural: 'des chiennes',
        ),
    ],
    examples: [
      if (cardSet.contains('chat_fr'))
        model.Example(
          id: 'chat_fr:1',
          cardKey: 'chat_fr',
          exampleIndex: 1,
          fr: 'Le chat dort.',
          zh: '猫在睡觉。',
          en: 'The cat sleeps.',
          audioAssetId: null,
        ),
    ],
    mediaAssets: [
      if (cardSet.contains('chat_fr'))
        model.MediaAsset(
          id: 'chat_fr:image:1',
          cardKey: 'chat_fr',
          type: model.MediaAssetType.image,
          index: 1,
          localPath: 'assets/images/chat.jpg',
          remotePath: 'assets/images/chat.jpg',
          sha256: null,
        ),
    ],
    memberships: [
      if (cardSet.contains('chat_fr'))
        model.CardGroupMembership(
          groupId: 'animals',
          cardKey: 'chat_fr',
          sortOrder: 1,
        ),
      if (cardSet.contains('chien_fr'))
        model.CardGroupMembership(
          groupId: 'animals',
          cardKey: 'chien_fr',
          sortOrder: 2,
        ),
      if (cardSet.contains('chat_fr'))
        model.CardGroupMembership(
          groupId: 'favorites',
          cardKey: 'chat_fr',
          sortOrder: 1,
        ),
    ],
  );
}
