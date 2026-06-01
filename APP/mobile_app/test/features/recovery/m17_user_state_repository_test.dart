import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/repositories.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late LibraryRepository libraries;
  late CardRepository cards;
  late LearningStateRepository learning;
  late UserStateRepository userStates;
  late SyncQueueRepository syncQueue;

  setUp(() async {
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    libraries = LibraryRepository(appDatabase);
    cards = CardRepository(appDatabase);
    learning = LearningStateRepository(appDatabase);
    userStates = UserStateRepository(appDatabase);
    syncQueue = SyncQueueRepository(appDatabase);
    await libraries.importBundle(_bundle());
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test(
    'global delete and restore keep content and enqueue sync changes',
    () async {
      await userStates.saveGlobalDeletion(
        userId: 'user-1',
        cardKey: 'chat_fr',
        isDeletedGlobal: true,
        updatedAt: DateTime.utc(2026, 5, 13, 1),
      );
      await userStates.saveGlobalDeletion(
        userId: 'user-1',
        cardKey: 'chat_fr',
        isDeletedGlobal: false,
        updatedAt: DateTime.utc(2026, 5, 13, 2),
      );

      final state = await learning.getCardState(
        userId: 'user-1',
        cardKey: 'chat_fr',
      );
      final card = await cards.getCard('chat_fr');
      final pending = await syncQueue.pending(userId: 'user-1');

      expect(state?.isDeletedGlobal, isFalse);
      expect(card?.card.frenchWord, 'chat');
      expect(pending, hasLength(1));
      expect(pending.single.operation, 'restore');
      expect(
        pending.every(
          (item) => item.entityType == SyncEntityTypes.userDeletedCard,
        ),
        isTrue,
      );
    },
  );

  test(
    'group removal and restore are group-specific and enqueue sync changes',
    () async {
      await userStates.saveGroupRemoval(
        userId: 'user-1',
        groupId: 'animals',
        cardKey: 'chat_fr',
        isRemoved: true,
        updatedAt: DateTime.utc(2026, 5, 13, 1),
      );

      var animals = await SqliteGroupRepository(
        appDatabase,
      ).progressForGroup(userId: 'user-1', groupId: 'animals');
      var favorites = await SqliteGroupRepository(
        appDatabase,
      ).progressForGroup(userId: 'user-1', groupId: 'favorites');
      expect(animals.visibleCardCount, 1);
      expect(favorites.visibleCardCount, 1);

      await userStates.saveGroupRemoval(
        userId: 'user-1',
        groupId: 'animals',
        cardKey: 'chat_fr',
        isRemoved: false,
        updatedAt: DateTime.utc(2026, 5, 13, 2),
      );
      animals = await SqliteGroupRepository(
        appDatabase,
      ).progressForGroup(userId: 'user-1', groupId: 'animals');
      favorites = await SqliteGroupRepository(
        appDatabase,
      ).progressForGroup(userId: 'user-1', groupId: 'favorites');

      final db = await appDatabase.open();
      final removalRows = await db.query(
        'user_group_removals',
        where: 'user_id = ? AND group_id = ? AND card_key = ?',
        whereArgs: <Object?>['user-1', 'animals', 'chat_fr'],
      );
      final pending = await syncQueue.pending(userId: 'user-1');

      expect(animals.visibleCardCount, 2);
      expect(favorites.visibleCardCount, 1);
      expect(removalRows, isEmpty);
      expect(pending, hasLength(1));
      expect(pending.single.operation, 'restore');
    },
  );
}

LocalLibraryBundle _bundle() {
  final now = DateTime.utc(2026, 5, 13);
  return LocalLibraryBundle(
    library: models.Library(
      id: 'default',
      version: 'v1',
      name: 'Default French Library',
      createdAt: now,
      updatedAt: now,
    ),
    groups: <models.VocabularyGroup>[
      models.VocabularyGroup(
        id: 'animals',
        libraryId: 'default',
        name: 'Animals',
        sortOrder: 1,
      ),
      models.VocabularyGroup(
        id: 'favorites',
        libraryId: 'default',
        name: 'Favorites',
        sortOrder: 2,
      ),
    ],
    cards: <models.Card>[
      models.Card(
        cardKey: 'chat_fr',
        libraryId: 'default',
        wordType: 'noun',
        frenchWord: 'chat',
        zhTranslation: '猫',
        enTranslation: 'cat',
        conceptExplanation: 'A small domestic animal.',
        initialFamiliarity: 0,
        archived: false,
      ),
      models.Card(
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
    ],
    nounDetails: <models.NounDetails>[
      models.NounDetails(
        cardKey: 'chat_fr',
        gender: models.Gender.masculine,
        mascSingular: 'un chat',
        mascPlural: 'des chats',
        femSingular: '0',
        femPlural: '0',
      ),
      models.NounDetails(
        cardKey: 'chien_fr',
        gender: models.Gender.masculine,
        mascSingular: 'un chien',
        mascPlural: 'des chiens',
        femSingular: 'une chienne',
        femPlural: 'des chiennes',
      ),
    ],
    examples: const <models.Example>[],
    mediaAssets: const <models.MediaAsset>[],
    memberships: <models.CardGroupMembership>[
      models.CardGroupMembership(
        groupId: 'animals',
        cardKey: 'chat_fr',
        sortOrder: 1,
      ),
      models.CardGroupMembership(
        groupId: 'animals',
        cardKey: 'chien_fr',
        sortOrder: 2,
      ),
      models.CardGroupMembership(
        groupId: 'favorites',
        cardKey: 'chat_fr',
        sortOrder: 1,
      ),
    ],
  );
}
