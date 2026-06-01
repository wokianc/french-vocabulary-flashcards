import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as model;
import 'package:french_vocab_mobile/data/repositories/repositories.dart';
import 'package:french_vocab_mobile/features/learning/learning.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late LibraryRepository libraries;
  late ImageStateRepository imageStates;
  late VisibilityRepository visibility;
  late CardImageDisplayController controller;

  setUp(() {
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    libraries = LibraryRepository(appDatabase);
    imageStates = ImageStateRepository(appDatabase);
    visibility = VisibilityRepository(appDatabase);
    controller = CardImageDisplayController(
      cardRepository: CardRepository(appDatabase),
      imageStateRepository: imageStates,
      visibilityRepository: visibility,
    );
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test('loads the first four cached images and hidden image state', () async {
    await libraries.importBundle(_bundle(imageCount: 5));
    await imageStates.setCurrentImageIndex(
      userId: 'user-1',
      cardKey: 'chat_fr',
      currentImageIndex: 4,
      syncStatus: model.SyncStatus.synced,
    );
    await visibility.setVisibility(
      userId: 'user-1',
      cardKey: 'chat_fr',
      elementKey: model.ElementKeys.imageBlock,
      isVisible: false,
      syncStatus: model.SyncStatus.synced,
    );

    final state = await controller.load(userId: 'user-1', cardKey: 'chat_fr');

    expect(state.cardKey, 'chat_fr');
    expect(state.images.map((asset) => asset.index), [1, 2, 3, 4]);
    expect(state.images.map((asset) => asset.localPath), [
      'cache/images/chat-1.jpg',
      'cache/images/chat-2.jpg',
      'cache/images/chat-3.jpg',
      'cache/images/chat-4.jpg',
    ]);
    expect(state.currentImageIndex, 4);
    expect(state.isImageVisible, isFalse);
  });

  test(
    'clamps a shared card image index when fewer images are available',
    () async {
      await libraries.importBundle(_bundle(imageCount: 2));
      await imageStates.setCurrentImageIndex(
        userId: 'user-1',
        cardKey: 'chat_fr',
        currentImageIndex: 4,
        syncStatus: model.SyncStatus.synced,
      );

      final state = await controller.load(userId: 'user-1', cardKey: 'chat_fr');

      expect(state.images, hasLength(2));
      expect(state.currentImageIndex, 2);
      expect(state.isImageVisible, isTrue);
    },
  );

  test('returns visible no-image state when the card has no images', () async {
    await libraries.importBundle(_bundle(imageCount: 0));

    final state = await controller.load(userId: 'user-1', cardKey: 'chat_fr');

    expect(state.hasImages, isFalse);
    expect(state.currentImageIndex, 1);
    expect(state.isImageVisible, isTrue);
  });
}

model.LocalLibraryBundle _bundle({required int imageCount}) {
  final createdAt = DateTime.utc(2026, 5, 13);
  return model.LocalLibraryBundle(
    library: model.Library(
      id: 'default',
      version: 'm15',
      name: 'French nouns',
      createdAt: createdAt,
      updatedAt: createdAt,
    ),
    groups: const [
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
    cards: const [
      model.Card(
        cardKey: 'chat_fr',
        libraryId: 'default',
        wordType: model.WordTypes.noun,
        frenchWord: 'chat',
        zhTranslation: '猫',
        enTranslation: 'cat',
        conceptExplanation: 'Common French noun.',
        initialFamiliarity: 0,
        archived: false,
      ),
    ],
    nounDetails: const [
      model.NounDetails(
        cardKey: 'chat_fr',
        gender: model.Gender.masculine,
        mascSingular: 'un chat',
        mascPlural: 'des chats',
        femSingular: '0',
        femPlural: '0',
      ),
    ],
    examples: const [],
    mediaAssets: [
      for (var index = 1; index <= imageCount; index += 1)
        model.MediaAsset(
          id: 'chat_fr:image:$index',
          cardKey: 'chat_fr',
          type: model.MediaAssetType.image,
          index: index,
          localPath: 'cache/images/chat-$index.jpg',
          remotePath: 'assets/images/chat-$index.jpg',
        ),
    ],
    memberships: const [
      model.CardGroupMembership(
        groupId: 'animals',
        cardKey: 'chat_fr',
        sortOrder: 1,
      ),
      model.CardGroupMembership(
        groupId: 'favorites',
        cardKey: 'chat_fr',
        sortOrder: 1,
      ),
    ],
  );
}
