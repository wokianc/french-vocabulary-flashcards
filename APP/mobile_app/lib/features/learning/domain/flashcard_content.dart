import 'package:flutter/foundation.dart';
import 'package:french_vocab_mobile/core/design/noun_gender.dart';

enum TranslationDisplayMode { chineseOnly, englishOnly, chineseAndEnglish }

@immutable
final class FlashcardImageContent {
  const FlashcardImageContent({
    required this.id,
    required this.label,
    this.localPath,
  });

  final String id;
  final String label;
  final String? localPath;
}

@immutable
final class FlashcardExampleContent {
  const FlashcardExampleContent({
    required this.index,
    this.frenchText,
    this.zhTranslation,
    this.enTranslation,
    this.hasAudio = false,
  }) : assert(index == 1 || index == 2);

  final int index;
  final String? frenchText;
  final String? zhTranslation;
  final String? enTranslation;
  final bool hasAudio;

  bool get hasAnyText {
    return _hasText(frenchText) ||
        _hasText(zhTranslation) ||
        _hasText(enTranslation);
  }
}

@immutable
final class FlashcardContent {
  const FlashcardContent({
    required this.cardKey,
    required this.groupId,
    required this.groupName,
    required this.frenchWord,
    required this.gender,
    this.zhTranslation,
    this.enTranslation,
    this.conceptExplanation,
    this.hasWordAudio = false,
    this.initialFamiliarity,
    this.translationMode = TranslationDisplayMode.chineseAndEnglish,
    this.images = const <FlashcardImageContent>[],
    this.examples = const <FlashcardExampleContent>[],
  }) : assert(
          initialFamiliarity == null ||
              (initialFamiliarity >= 0 && initialFamiliarity <= 10),
        );

  final String cardKey;
  final String groupId;
  final String groupName;
  final String frenchWord;
  final NounGender gender;
  final String? zhTranslation;
  final String? enTranslation;
  final String? conceptExplanation;
  final bool hasWordAudio;
  final int? initialFamiliarity;
  final TranslationDisplayMode translationMode;
  final List<FlashcardImageContent> images;
  final List<FlashcardExampleContent> examples;

  FlashcardContent copyWith({
    bool? hasWordAudio,
    List<FlashcardImageContent>? images,
    List<FlashcardExampleContent>? examples,
  }) {
    return FlashcardContent(
      cardKey: cardKey,
      groupId: groupId,
      groupName: groupName,
      frenchWord: frenchWord,
      gender: gender,
      zhTranslation: zhTranslation,
      enTranslation: enTranslation,
      conceptExplanation: conceptExplanation,
      hasWordAudio: hasWordAudio ?? this.hasWordAudio,
      initialFamiliarity: initialFamiliarity,
      translationMode: translationMode,
      images: images ?? this.images,
      examples: examples ?? this.examples,
    );
  }

  FlashcardContent retainFirstPageSurfaceOnly({
    required int currentImageIndex,
  }) {
    final retainedImage =
        currentImageIndex >= 0 && currentImageIndex < images.length
            ? <FlashcardImageContent>[images[currentImageIndex]]
            : const <FlashcardImageContent>[];
    return copyWith(
      hasWordAudio: false,
      images: retainedImage,
      examples: const <FlashcardExampleContent>[],
    );
  }

  FlashcardContent releaseLoadedContent() {
    return copyWith(
      hasWordAudio: false,
      images: const <FlashcardImageContent>[],
      examples: const <FlashcardExampleContent>[],
    );
  }

  FlashcardExampleContent? exampleAt(int index) {
    for (final example in examples) {
      if (example.index == index) {
        return example;
      }
    }
    return null;
  }
}

abstract interface class FlashcardContentRepository {
  Future<List<FlashcardContent>> cardsForGroup({
    required String groupId,
    required String groupName,
  });
}

abstract interface class ProgressiveFlashcardContentRepository
    implements FlashcardContentRepository {
  Future<FlashcardContent> loadFirstPageSurface({
    required FlashcardContent content,
  });

  Future<FlashcardContent> loadCurrentFirstPageDeferred({
    required FlashcardContent content,
  });

  Future<FlashcardContent> loadPageContent({
    required FlashcardContent content,
    required int pageIndex,
  });
}

bool _hasText(String? value) => value != null && value.trim().isNotEmpty;
