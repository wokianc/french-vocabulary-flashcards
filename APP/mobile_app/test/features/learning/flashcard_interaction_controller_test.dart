import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/features/learning/application/flashcard_interaction_controller.dart';

void main() {
  group('FlashcardInteractionController', () {
    test('keeps visibility draft transient until familiarity is submitted', () {
      final commits = <FlashcardFamiliarityCommit>[];
      final controller = FlashcardInteractionController(
        cards: <FlashcardContent>[
          _content('chat_fr', 'chat'),
          _content('pain_fr', 'pain'),
        ],
        onFamiliaritySubmitted: commits.add,
      );

      controller.toggleVisibility(models.ElementKeys.translationBlock);

      expect(
        controller.isVisible(models.ElementKeys.translationBlock),
        isFalse,
      );
      expect(commits, isEmpty);

      controller.submitFamiliarity(8);

      expect(commits, hasLength(1));
      expect(commits.single.cardKey, 'chat_fr');
      expect(commits.single.familiarity, 8);
      expect(
        commits.single.visibilityStates[models.ElementKeys.translationBlock],
        isFalse,
      );
      expect(controller.currentCard.card.cardKey, 'pain_fr');
    });

    test('keeps image swipes separate from previous-card recovery', () {
      final controller = FlashcardInteractionController(
        cards: <FlashcardContent>[
          _content('chat_fr', 'chat'),
          _content('pain_fr', 'pain'),
        ],
      );

      controller.submitFamiliarity(6);
      expect(controller.currentCard.card.cardKey, 'pain_fr');

      controller.handleImageVerticalSwipe(-80);
      expect(controller.currentImageIndex, 1);

      controller.recoverPreviousCardFromGesture(
        verticalDelta: 80,
        fromImageArea: true,
      );
      expect(controller.currentCard.card.cardKey, 'pain_fr');

      controller.recoverPreviousCardFromGesture(verticalDelta: 80);
      expect(controller.currentCard.card.cardKey, 'chat_fr');
    });

    test('requires a clear horizontal threshold for page switching', () {
      final controller = FlashcardInteractionController(
        cards: <FlashcardContent>[_content('chat_fr', 'chat')],
      );

      controller.handleHorizontalSwipe(-20);
      expect(controller.page, FlashcardPage.first);

      controller.handleHorizontalSwipe(-80);
      expect(controller.page, FlashcardPage.second);

      controller.handleHorizontalSwipe(80);
      expect(controller.page, FlashcardPage.first);
    });
  });
}

FlashcardContent _content(String cardKey, String word) {
  return FlashcardContent(
    card: models.Card(
      cardKey: cardKey,
      libraryId: 'library',
      wordType: models.WordTypes.noun,
      frenchWord: word,
      zhTranslation: 'translation',
      enTranslation: 'translation',
      initialFamiliarity: 0,
      archived: false,
    ),
    wordAudioAvailable: true,
    nounForms: FlashcardNounForms(
      gender: models.Gender.masculine,
      masculineSingular: word,
      masculinePlural: '${word}s',
      feminineSingular: '0',
      femininePlural: '0',
    ),
    images: const <FlashcardImageContent>[
      FlashcardImageContent(index: 1, label: 'Image 1'),
      FlashcardImageContent(index: 2, label: 'Image 2'),
    ],
    examples: <FlashcardExampleContent>[
      FlashcardExampleContent(
        index: 1,
        fr: 'Example $word one.',
        en: 'Example one.',
        audioAvailable: true,
      ),
      FlashcardExampleContent(
        index: 2,
        fr: 'Example $word two.',
        en: 'Example two.',
        audioAvailable: true,
      ),
    ],
  );
}
