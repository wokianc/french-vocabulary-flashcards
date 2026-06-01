import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/repositories.dart';
import 'package:french_vocab_mobile/features/learning/data/group_flashcard_content_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late GroupFlashcardContentRepository repository;

  setUp(() async {
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    await LibraryRepository(appDatabase).importBundle(_bundle());
    repository = GroupFlashcardContentRepository(
      groupRepository: SqliteGroupRepository(appDatabase),
      cardRepository: CardRepository(appDatabase),
      userId: 'user-1',
    );
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test('loads the queue as first-page text shells without heavy content',
      () async {
    final cards = await repository.cardsForGroup(
      groupId: 'daily',
      groupName: 'Daily',
    );

    expect(cards.map((card) => card.cardKey), <String>['chat_fr']);
    expect(cards.single.frenchWord, 'chat');
    expect(cards.single.images, isEmpty);
    expect(cards.single.examples, isEmpty);
    expect(cards.single.hasWordAudio, isFalse);
  });

  test('progressively loads first image, current deferred media, then page 2',
      () async {
    final shell = (await repository.cardsForGroup(
      groupId: 'daily',
      groupName: 'Daily',
    ))
        .single;

    final surface = await repository.loadFirstPageSurface(content: shell);
    expect(surface.images.map((image) => image.id), <String>[
      'chat_fr:image:1',
    ]);
    expect(surface.hasWordAudio, isFalse);
    expect(surface.examples, isEmpty);

    final deferred = await repository.loadCurrentFirstPageDeferred(
      content: surface,
    );
    expect(deferred.hasWordAudio, isTrue);
    expect(deferred.images.map((image) => image.id), <String>[
      'chat_fr:image:1',
      'chat_fr:image:2',
      'chat_fr:image:3',
    ]);
    expect(deferred.examples, isEmpty);

    final pageTwo = await repository.loadPageContent(
      content: deferred,
      pageIndex: 2,
    );
    expect(pageTwo.examples.map((example) => example.index), <int>[1, 2]);
    expect(pageTwo.examples.first.hasAudio, isTrue);
    expect(pageTwo.examples.last.hasAudio, isFalse);
  });
}

models.LocalLibraryBundle _bundle() {
  final now = DateTime.utc(2026, 5, 14);
  return models.LocalLibraryBundle(
    library: models.Library(
      id: 'library',
      version: 'progressive',
      name: 'French nouns',
      createdAt: now,
      updatedAt: now,
    ),
    groups: const <models.VocabularyGroup>[
      models.VocabularyGroup(
        id: 'daily',
        libraryId: 'library',
        name: 'Daily',
        sortOrder: 1,
      ),
    ],
    cards: const <models.Card>[
      models.Card(
        cardKey: 'chat_fr',
        libraryId: 'library',
        wordType: models.WordTypes.noun,
        frenchWord: 'chat',
        zhTranslation: 'cat zh',
        enTranslation: 'cat',
        conceptExplanation: 'A small domestic animal.',
        initialFamiliarity: 0,
        archived: false,
      ),
    ],
    nounDetails: const <models.NounDetails>[
      models.NounDetails(
        cardKey: 'chat_fr',
        gender: models.Gender.masculine,
        mascSingular: 'un chat',
        mascPlural: 'des chats',
        femSingular: '',
        femPlural: '',
      ),
    ],
    examples: const <models.Example>[
      models.Example(
        id: 'chat_fr:example:1',
        cardKey: 'chat_fr',
        exampleIndex: 1,
        fr: 'Le chat dort.',
        zh: 'The cat sleeps zh',
        en: 'The cat sleeps.',
        audioAssetId: 'chat_fr:example_audio:1',
      ),
      models.Example(
        id: 'chat_fr:example:2',
        cardKey: 'chat_fr',
        exampleIndex: 2,
        fr: 'Je vois un chat.',
        zh: 'I see a cat zh',
        en: 'I see a cat.',
      ),
    ],
    mediaAssets: const <models.MediaAsset>[
      models.MediaAsset(
        id: 'chat_fr:image:2',
        cardKey: 'chat_fr',
        type: models.MediaAssetType.image,
        index: 2,
        localPath: 'cache/images/chat-2.jpg',
      ),
      models.MediaAsset(
        id: 'chat_fr:image:1',
        cardKey: 'chat_fr',
        type: models.MediaAssetType.image,
        index: 1,
        localPath: 'cache/images/chat-1.jpg',
      ),
      models.MediaAsset(
        id: 'chat_fr:image:3',
        cardKey: 'chat_fr',
        type: models.MediaAssetType.image,
        index: 3,
        localPath: 'cache/images/chat-3.jpg',
      ),
      models.MediaAsset(
        id: 'chat_fr:word_audio:0',
        cardKey: 'chat_fr',
        type: models.MediaAssetType.wordAudio,
        localPath: 'cache/audio/chat.mp3',
      ),
      models.MediaAsset(
        id: 'chat_fr:example_audio:1',
        cardKey: 'chat_fr',
        type: models.MediaAssetType.exampleAudio,
        index: 1,
        localPath: 'cache/audio/chat-example-1.mp3',
      ),
    ],
    memberships: const <models.CardGroupMembership>[
      models.CardGroupMembership(
        groupId: 'daily',
        cardKey: 'chat_fr',
        sortOrder: 1,
      ),
    ],
  );
}
