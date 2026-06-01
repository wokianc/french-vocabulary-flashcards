import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/repositories.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Directory tempDir;
  late AppDatabase appDatabase;
  late LibraryRepository libraries;
  late CardRepository cards;
  late LearningStateRepository learningStates;
  late UserStateRepository userStates;
  late SyncQueueRepository syncQueue;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('m17_recovery_test_');
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: path.join(tempDir.path, 'mobile.sqlite'),
    );
    libraries = LibraryRepository(appDatabase);
    cards = CardRepository(appDatabase);
    learningStates = LearningStateRepository(appDatabase);
    userStates = UserStateRepository(appDatabase);
    syncQueue = SyncQueueRepository(appDatabase);
    await libraries.importBundle(_bundle());
  });

  tearDown(() async {
    await appDatabase.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('global delete and restore do not delete content', () async {
    await userStates.saveGlobalDeletion(
      userId: 'user-1',
      cardKey: 'chat_fr',
      isDeletedGlobal: true,
      updatedAt: DateTime.utc(2026, 5, 13, 1),
    );

    final deletedState = await learningStates.getCardState(
      userId: 'user-1',
      cardKey: 'chat_fr',
    );
    final contentCard = await cards.getCard('chat_fr');
    var pending = await syncQueue.pending(userId: 'user-1');

    expect(deletedState?.isDeletedGlobal, isTrue);
    expect(contentCard?.card.archived, isFalse);
    expect(pending.single.entityType, SyncEntityTypes.userDeletedCard);
    expect(pending.single.operation, 'delete');
    expect(pending.single.payload['is_deleted_global'], isTrue);

    await userStates.saveGlobalDeletion(
      userId: 'user-1',
      cardKey: 'chat_fr',
      isDeletedGlobal: false,
      updatedAt: DateTime.utc(2026, 5, 13, 2),
    );

    final restoredState = await learningStates.getCardState(
      userId: 'user-1',
      cardKey: 'chat_fr',
    );
    pending = await syncQueue.pending(userId: 'user-1');

    expect(restoredState?.isDeletedGlobal, isFalse);
    expect(pending, hasLength(1));
    expect(pending.single.operation, 'restore');
    expect(pending.single.payload['is_deleted_global'], isFalse);
  });

  test('group remove and restore only affect the selected group', () async {
    await userStates.saveGroupRemoval(
      userId: 'user-1',
      groupId: 'animals',
      cardKey: 'chat_fr',
      isRemoved: true,
      updatedAt: DateTime.utc(2026, 5, 13, 1),
    );

    var db = await appDatabase.open();
    var removals = await db.query(
      'user_group_removals',
      where: 'user_id = ? AND group_id = ? AND card_key = ?',
      whereArgs: ['user-1', 'animals', 'chat_fr'],
    );
    var pending = await syncQueue.pending(userId: 'user-1');

    expect(removals.single['is_removed'], 1);
    expect(pending.single.entityType, SyncEntityTypes.userGroupRemoval);
    expect(pending.single.operation, 'remove');
    expect(pending.single.payload['group_id'], 'animals');
    expect(pending.single.payload['is_removed'], isTrue);

    await userStates.saveGroupRemoval(
      userId: 'user-1',
      groupId: 'animals',
      cardKey: 'chat_fr',
      isRemoved: false,
      updatedAt: DateTime.utc(2026, 5, 13, 2),
    );

    db = await appDatabase.open();
    removals = await db.query(
      'user_group_removals',
      where: 'user_id = ? AND group_id = ? AND card_key = ?',
      whereArgs: ['user-1', 'animals', 'chat_fr'],
    );
    pending = await syncQueue.pending(userId: 'user-1');

    expect(removals, isEmpty);
    expect(pending, hasLength(1));
    expect(pending.single.operation, 'restore');
    expect(pending.single.payload['group_id'], 'animals');
    expect(pending.single.payload['is_removed'], isFalse);
  });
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
    groups: [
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
    cards: [
      models.Card(
        cardKey: 'chat_fr',
        libraryId: 'default',
        wordType: 'noun',
        frenchWord: 'chat',
        zhTranslation: '猫',
        enTranslation: 'cat',
        initialFamiliarity: 0,
        archived: false,
      ),
    ],
    nounDetails: [
      models.NounDetails(
        cardKey: 'chat_fr',
        gender: models.Gender.masculine,
        mascSingular: 'un chat',
        mascPlural: 'des chats',
        femSingular: '0',
        femPlural: '0',
      ),
    ],
    examples: const [],
    mediaAssets: const [],
    memberships: [
      models.CardGroupMembership(
        groupId: 'animals',
        cardKey: 'chat_fr',
        sortOrder: 1,
      ),
      models.CardGroupMembership(
        groupId: 'favorites',
        cardKey: 'chat_fr',
        sortOrder: 1,
      ),
    ],
  );
}
