import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as model;
import 'package:french_vocab_mobile/data/repositories/in_memory_group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/repositories.dart';
import 'package:french_vocab_mobile/features/search/data/global_search_repository.dart';
import 'package:french_vocab_mobile/features/search/domain/global_search_models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late LibraryRepository libraries;
  late UserStateRepository userStates;
  late SqliteGlobalSearchRepository searchRepository;

  setUp(() {
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    libraries = LibraryRepository(appDatabase);
    userStates = UserStateRepository(appDatabase);
    searchRepository = SqliteGlobalSearchRepository(
      appDatabase,
      userStateRepository: userStates,
    );
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test(
    'searches offline content, examples, statuses, and text overrides',
    () async {
      await libraries.importBundle(_bundle());
      await userStates.saveFamiliarityRating(
        userId: 'user-1',
        cardKey: 'chat_fr',
        familiarity: 10,
        visibilityStates: const <String, bool>{},
        updatedAt: DateTime.utc(2026, 5, 13, 1),
      );
      await userStates.saveTextOverride(
        userId: 'user-1',
        cardKey: 'chat_fr',
        fieldKey: model.EditableFieldKeys.frenchWord,
        overrideText: 'minou',
        updatedAt: DateTime.utc(2026, 5, 13, 2),
      );
      await userStates.saveTextOverride(
        userId: 'user-1',
        cardKey: 'chat_fr',
        fieldKey: model.EditableFieldKeys.zhTranslation,
        overrideText: '猫咪',
        updatedAt: DateTime.utc(2026, 5, 13, 2),
      );
      await userStates.saveTextOverride(
        userId: 'user-1',
        cardKey: 'chat_fr',
        fieldKey: model.EditableFieldKeys.example1En,
        overrideText: 'The kitty naps.',
        updatedAt: DateTime.utc(2026, 5, 13, 2),
      );
      await userStates.saveGlobalDeletion(
        userId: 'user-1',
        cardKey: 'chien_fr',
        isDeletedGlobal: true,
        updatedAt: DateTime.utc(2026, 5, 13, 3),
      );
      await userStates.saveGroupRemoval(
        userId: 'user-1',
        groupId: 'animals',
        cardKey: 'pain_fr',
        isRemoved: true,
        updatedAt: DateTime.utc(2026, 5, 13, 4),
      );

      final overrideResults = await searchRepository.search(
        const GlobalSearchQuery(userId: 'user-1', text: 'minou'),
      );
      expect(overrideResults, hasLength(1));
      expect(overrideResults.single.cardKey, 'chat_fr');
      expect(overrideResults.single.frenchWord, 'minou');
      expect(overrideResults.single.translation, '猫咪');
      expect(overrideResults.single.status, SearchCardStatus.mastered);

      final exampleResults = await searchRepository.search(
        const GlobalSearchQuery(userId: 'user-1', text: 'kitty'),
      );
      expect(exampleResults.single.cardKey, 'chat_fr');
      expect(exampleResults.single.matchedSnippet, contains('Example English'));

      final deletedResults = await searchRepository.search(
        const GlobalSearchQuery(userId: 'user-1', text: 'dog'),
      );
      expect(deletedResults.single.cardKey, 'chien_fr');
      expect(deletedResults.single.status, SearchCardStatus.deleted);
      expect(deletedResults.single.canRestore, isTrue);

      final removedResults = await searchRepository.search(
        const GlobalSearchQuery(userId: 'user-1', text: 'bread'),
      );
      expect(removedResults.single.cardKey, 'pain_fr');
      expect(removedResults.single.status, SearchCardStatus.removed);
      expect(removedResults.single.removedGroupIds, ['animals']);

      await searchRepository.restoreCard(
        const GlobalSearchRestoreRequest(userId: 'user-1', cardKey: 'chien_fr'),
      );
      await searchRepository.restoreCard(
        const GlobalSearchRestoreRequest(userId: 'user-1', cardKey: 'pain_fr'),
      );

      final restoredDeleted = await searchRepository.search(
        const GlobalSearchQuery(userId: 'user-1', text: 'dog'),
      );
      final restoredRemoved = await searchRepository.search(
        const GlobalSearchQuery(userId: 'user-1', text: 'bread'),
      );

      expect(restoredDeleted.single.status, SearchCardStatus.active);
      expect(restoredRemoved.single.status, SearchCardStatus.active);
    },
  );

  test(
    'snapshot repository restores scaffold deleted and removed cards',
    () async {
      final repository = SnapshotGlobalSearchRepository(
        InMemoryGroupRepository(),
      );

      final beforeRestore = await repository.search(
        const GlobalSearchQuery(
          userId: InMemoryGroupRepository.defaultUserId,
          text: 'bread',
        ),
      );

      expect(beforeRestore.single.cardKey, 'pain_fr');
      expect(beforeRestore.single.status, SearchCardStatus.deleted);
      expect(beforeRestore.single.removedGroupIds, ['empty-practice']);

      await repository.restoreCard(
        const GlobalSearchRestoreRequest(
          userId: InMemoryGroupRepository.defaultUserId,
          cardKey: 'pain_fr',
        ),
      );

      final afterRestore = await repository.search(
        const GlobalSearchQuery(
          userId: InMemoryGroupRepository.defaultUserId,
          text: 'bread',
        ),
      );

      expect(afterRestore.single.status, SearchCardStatus.active);
      expect(afterRestore.single.removedGroupIds, isEmpty);
    },
  );
}

model.LocalLibraryBundle _bundle() {
  final now = DateTime.utc(2026, 5, 13);
  return model.LocalLibraryBundle(
    library: model.Library(
      id: 'default',
      version: 'v1',
      name: 'Default French Library',
      createdAt: now,
      updatedAt: now,
    ),
    groups: <model.VocabularyGroup>[
      model.VocabularyGroup(
        id: 'animals',
        libraryId: 'default',
        name: 'Animals',
        sortOrder: 1,
      ),
    ],
    cards: <model.Card>[
      model.Card(
        cardKey: 'chat_fr',
        libraryId: 'default',
        wordType: model.WordTypes.noun,
        frenchWord: 'chat',
        zhTranslation: '猫',
        enTranslation: 'cat',
        conceptExplanation: 'A small domestic animal.',
        initialFamiliarity: 0,
        archived: false,
      ),
      model.Card(
        cardKey: 'chien_fr',
        libraryId: 'default',
        wordType: model.WordTypes.noun,
        frenchWord: 'chien',
        zhTranslation: '狗',
        enTranslation: 'dog',
        conceptExplanation: 'A domestic animal.',
        initialFamiliarity: 0,
        archived: false,
      ),
      model.Card(
        cardKey: 'pain_fr',
        libraryId: 'default',
        wordType: model.WordTypes.noun,
        frenchWord: 'pain',
        zhTranslation: '面包',
        enTranslation: 'bread',
        conceptExplanation: 'A baked food noun.',
        initialFamiliarity: 0,
        archived: false,
      ),
    ],
    nounDetails: <model.NounDetails>[
      _noun('chat_fr'),
      _noun('chien_fr'),
      _noun('pain_fr'),
    ],
    examples: const <model.Example>[
      model.Example(
        id: 'chat_fr:1',
        cardKey: 'chat_fr',
        exampleIndex: 1,
        fr: 'Le chat dort.',
        zh: '猫在睡觉。',
        en: 'The cat sleeps.',
      ),
    ],
    mediaAssets: const <model.MediaAsset>[],
    memberships: const <model.CardGroupMembership>[
      model.CardGroupMembership(
        groupId: 'animals',
        cardKey: 'chat_fr',
        sortOrder: 1,
      ),
      model.CardGroupMembership(
        groupId: 'animals',
        cardKey: 'chien_fr',
        sortOrder: 2,
      ),
      model.CardGroupMembership(
        groupId: 'animals',
        cardKey: 'pain_fr',
        sortOrder: 3,
      ),
    ],
  );
}

model.NounDetails _noun(String cardKey) {
  return model.NounDetails(
    cardKey: cardKey,
    gender: model.Gender.masculine,
    mascSingular: 'un',
    mascPlural: 'des',
    femSingular: '0',
    femPlural: '0',
  );
}
