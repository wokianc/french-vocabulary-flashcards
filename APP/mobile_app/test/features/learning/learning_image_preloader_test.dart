import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/features/learning/application/learning_image_preloader.dart';

void main() {
  group('LearningImagePreloader', () {
    test('plans only the visible first image for current and next two cards',
        () {
      const preloader = LearningImagePreloader();
      final assets = preloader.firstPageVisibleImageAssets(
        cards: const <models.Card>[
          _TestCards.current,
          _TestCards.nextOne,
          _TestCards.nextTwo,
          _TestCards.nextThree,
        ],
        mediaByCardKey: <String, List<models.MediaAsset>>{
          'chat_fr': <models.MediaAsset>[
            _image(id: 'current-image', cardKey: 'chat_fr', path: 'chat.png'),
          ],
          'pain_fr': <models.MediaAsset>[
            _audio(id: 'next-audio', cardKey: 'pain_fr'),
            _image(
              id: 'next-image-2',
              cardKey: 'pain_fr',
              index: 2,
              path: 'pain-2.png',
            ),
            _image(
              id: 'next-image-1',
              cardKey: 'pain_fr',
              index: 1,
              path: 'pain-1.png',
            ),
            _image(
              id: 'missing-image',
              cardKey: 'pain_fr',
              path: 'missing.png',
              isMissing: true,
            ),
          ],
          'livre_fr': <models.MediaAsset>[
            _image(id: 'empty-path', cardKey: 'livre_fr'),
            _image(
              id: 'third-card-image',
              cardKey: 'livre_fr',
              path: 'livre.png',
            ),
          ],
          'eau_fr': <models.MediaAsset>[
            _image(id: 'too-far', cardKey: 'eau_fr', path: 'eau.png'),
          ],
        },
        currentIndex: 0,
      );

      expect(assets.map((asset) => asset.id), <String>[
        'current-image',
        'next-image-1',
        'third-card-image',
      ]);
      expect(
        assets.every((asset) => asset.type == models.MediaAssetType.image),
        isTrue,
      );
    });

    test('returns no assets when there are no next cards', () {
      const preloader = LearningImagePreloader();

      expect(
        preloader.firstPageVisibleImageAssets(
          cards: const <models.Card>[_TestCards.current],
          mediaByCardKey: const <String, List<models.MediaAsset>>{},
          currentIndex: 0,
        ),
        isEmpty,
      );
    });
  });
}

abstract final class _TestCards {
  static const current = models.Card(
    cardKey: 'chat_fr',
    libraryId: 'library',
    wordType: models.WordTypes.noun,
    frenchWord: 'chat',
    initialFamiliarity: 0,
    archived: false,
  );
  static const nextOne = models.Card(
    cardKey: 'pain_fr',
    libraryId: 'library',
    wordType: models.WordTypes.noun,
    frenchWord: 'pain',
    initialFamiliarity: 0,
    archived: false,
  );
  static const nextTwo = models.Card(
    cardKey: 'livre_fr',
    libraryId: 'library',
    wordType: models.WordTypes.noun,
    frenchWord: 'livre',
    initialFamiliarity: 0,
    archived: false,
  );
  static const nextThree = models.Card(
    cardKey: 'eau_fr',
    libraryId: 'library',
    wordType: models.WordTypes.noun,
    frenchWord: 'eau',
    initialFamiliarity: 0,
    archived: false,
  );
}

models.MediaAsset _image({
  required String id,
  required String cardKey,
  String path = '',
  int? index,
  bool isMissing = false,
}) {
  return models.MediaAsset(
    id: id,
    cardKey: cardKey,
    type: models.MediaAssetType.image,
    index: index,
    localPath: path,
    isMissing: isMissing,
  );
}

models.MediaAsset _audio({required String id, required String cardKey}) {
  return models.MediaAsset(
    id: id,
    cardKey: cardKey,
    type: models.MediaAssetType.wordAudio,
    localPath: 'audio.mp3',
  );
}
