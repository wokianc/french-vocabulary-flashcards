import 'package:french_vocab_mobile/core/design/noun_gender.dart';
import 'package:french_vocab_mobile/features/learning/domain/flashcard_content.dart';

final class MockFlashcardContentRepository
    implements FlashcardContentRepository {
  const MockFlashcardContentRepository();

  @override
  Future<List<FlashcardContent>> cardsForGroup({
    required String groupId,
    required String groupName,
  }) async {
    return switch (groupId) {
      'review-set' => <FlashcardContent>[
          _reviewCard(groupId: groupId, groupName: groupName),
        ],
      _ => <FlashcardContent>[
          _dailyCard(groupId: groupId, groupName: groupName),
          _breadCard(groupId: groupId, groupName: groupName),
        ],
    };
  }

  FlashcardContent _dailyCard({
    required String groupId,
    required String groupName,
  }) {
    return FlashcardContent(
      cardKey: 'chat_fr',
      groupId: groupId,
      groupName: groupName,
      frenchWord: 'chat',
      gender: NounGender.masculine,
      zhTranslation: '猫',
      enTranslation: 'cat',
      conceptExplanation:
          'A small domestic animal commonly kept at home; in French, the '
          'noun is masculine when referring to the generic word.',
      hasWordAudio: true,
      initialFamiliarity: 7,
      images: const <FlashcardImageContent>[
        FlashcardImageContent(id: 'chat-image-1', label: 'Image 1'),
        FlashcardImageContent(id: 'chat-image-2', label: 'Image 2'),
        FlashcardImageContent(id: 'chat-image-3', label: 'Image 3'),
      ],
      examples: const <FlashcardExampleContent>[
        FlashcardExampleContent(
          index: 1,
          frenchText: 'Le chat dort sur le canapé.',
          zhTranslation: '猫在沙发上睡觉。',
          enTranslation: 'The cat is sleeping on the sofa.',
          hasAudio: true,
        ),
        FlashcardExampleContent(
          index: 2,
          frenchText: 'Le mot chat reste dans la phrase.',
          zhTranslation: '我看见了一只黑猫。',
          enTranslation: 'I saw a black cat.',
        ),
      ],
    );
  }

  FlashcardContent _reviewCard({
    required String groupId,
    required String groupName,
  }) {
    return FlashcardContent(
      cardKey: 'amie_fr',
      groupId: groupId,
      groupName: groupName,
      frenchWord: 'amie',
      gender: NounGender.feminine,
      zhTranslation: '朋友',
      enTranslation: 'female friend',
      conceptExplanation:
          'A feminine noun used for a female friend; the masculine form is '
          'ami.',
      initialFamiliarity: 4,
      examples: const <FlashcardExampleContent>[
        FlashcardExampleContent(
          index: 1,
          frenchText: 'Mon amie habite à Lyon.',
          zhTranslation: '我的朋友住在里昂。',
          enTranslation: 'My friend lives in Lyon.',
        ),
      ],
    );
  }

  FlashcardContent _breadCard({
    required String groupId,
    required String groupName,
  }) {
    return FlashcardContent(
      cardKey: 'pain_fr',
      groupId: groupId,
      groupName: groupName,
      frenchWord: 'pain',
      gender: NounGender.masculine,
      zhTranslation: '面包',
      enTranslation: 'bread',
      conceptExplanation:
          'A common masculine French noun for bread, used in everyday meals.',
      hasWordAudio: true,
      initialFamiliarity: 2,
      images: const <FlashcardImageContent>[
        FlashcardImageContent(id: 'pain-image-1', label: 'Image 1'),
        FlashcardImageContent(id: 'pain-image-2', label: 'Image 2'),
      ],
      examples: const <FlashcardExampleContent>[
        FlashcardExampleContent(
          index: 1,
          frenchText: 'Le pain est chaud.',
          zhTranslation: '面包是热的。',
          enTranslation: 'The bread is warm.',
          hasAudio: true,
        ),
        FlashcardExampleContent(
          index: 2,
          frenchText: 'Je mange du pain.',
          zhTranslation: '我吃面包。',
          enTranslation: 'I eat bread.',
        ),
      ],
    );
  }
}
