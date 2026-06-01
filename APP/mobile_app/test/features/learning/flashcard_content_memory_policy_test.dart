import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/core/design/noun_gender.dart';
import 'package:french_vocab_mobile/features/learning/domain/flashcard_content.dart';

void main() {
  group('FlashcardContent memory policy', () {
    test('retains only the currently visible first-page surface image', () {
      final retained = _fullContent().retainFirstPageSurfaceOnly(
        currentImageIndex: 1,
      );

      expect(retained.hasWordAudio, isFalse);
      expect(retained.examples, isEmpty);
      expect(retained.images.map((image) => image.id), <String>['image-2']);
      expect(retained.frenchWord, 'chat');
      expect(retained.zhTranslation, 'cat zh');
      expect(retained.conceptExplanation, 'A small domestic animal.');
    });

    test('releases all loaded media and page content', () {
      final released = _fullContent().releaseLoadedContent();

      expect(released.hasWordAudio, isFalse);
      expect(released.images, isEmpty);
      expect(released.examples, isEmpty);
      expect(released.frenchWord, 'chat');
    });
  });
}

FlashcardContent _fullContent() {
  return const FlashcardContent(
    cardKey: 'chat_fr',
    groupId: 'daily',
    groupName: 'Daily',
    frenchWord: 'chat',
    gender: NounGender.masculine,
    zhTranslation: 'cat zh',
    enTranslation: 'cat',
    conceptExplanation: 'A small domestic animal.',
    hasWordAudio: true,
    images: <FlashcardImageContent>[
      FlashcardImageContent(id: 'image-1', label: 'Image 1'),
      FlashcardImageContent(id: 'image-2', label: 'Image 2'),
      FlashcardImageContent(id: 'image-3', label: 'Image 3'),
    ],
    examples: <FlashcardExampleContent>[
      FlashcardExampleContent(index: 1, frenchText: 'Le chat dort.'),
      FlashcardExampleContent(index: 2, frenchText: 'Je vois un chat.'),
    ],
  );
}
