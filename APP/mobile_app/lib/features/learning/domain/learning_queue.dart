import 'package:french_vocab_mobile/data/models/models.dart';

final class LearningQueueItem {
  LearningQueueItem({required this.card, required int familiarity})
      : familiarity = requireIntRange(
          familiarity,
          key: 'familiarity',
          min: 0,
          max: 10,
        );

  final Card card;
  final int familiarity;

  String get cardKey => card.cardKey;

  String get frenchWord => card.frenchWord;
}

final class LearningQueueRound {
  LearningQueueRound({
    required this.groupId,
    required Iterable<LearningQueueItem> items,
  }) : items = List<LearningQueueItem>.unmodifiable(items);

  const LearningQueueRound.empty({required this.groupId})
      : items = const <LearningQueueItem>[];

  final String groupId;
  final List<LearningQueueItem> items;

  bool get isEmpty => items.isEmpty;

  bool get isNotEmpty => items.isNotEmpty;

  int get length => items.length;

  int get lastIndex => items.length - 1;

  LearningQueueItem? itemAt(int index) {
    if (index < 0 || index >= items.length) {
      return null;
    }
    return items[index];
  }

  bool shouldPrepareNextRound(int currentIndex) {
    if (items.isEmpty || currentIndex < 0 || currentIndex > lastIndex) {
      return false;
    }
    final preparationIndex = items.length <= 2 ? 0 : items.length - 2;
    return currentIndex >= preparationIndex;
  }

  LearningQueuePreloadPlan preloadPlanFor(int currentIndex) {
    if (items.isEmpty) {
      return LearningQueuePreloadPlan.empty;
    }
    if (currentIndex < 0 || currentIndex > lastIndex) {
      throw RangeError.index(currentIndex, items, 'currentIndex');
    }

    final cardKeys = items
        .skip(currentIndex)
        .take(3)
        .map((item) => item.cardKey)
        .toList(growable: false);

    return LearningQueuePreloadPlan(
      textCardKeys: cardKeys,
      imageCardKeys: cardKeys,
      audioCardKey: items[currentIndex].cardKey,
    );
  }
}

final class LearningQueuePreloadPlan {
  factory LearningQueuePreloadPlan({
    required Iterable<String> textCardKeys,
    required Iterable<String> imageCardKeys,
    required String? audioCardKey,
  }) {
    return LearningQueuePreloadPlan._(
      textCardKeys: List<String>.unmodifiable(textCardKeys),
      imageCardKeys: List<String>.unmodifiable(imageCardKeys),
      audioCardKey: audioCardKey,
    );
  }

  const LearningQueuePreloadPlan._({
    required this.textCardKeys,
    required this.imageCardKeys,
    required this.audioCardKey,
  });

  static const empty = LearningQueuePreloadPlan._(
    textCardKeys: <String>[],
    imageCardKeys: <String>[],
    audioCardKey: null,
  );

  final List<String> textCardKeys;
  final List<String> imageCardKeys;
  final String? audioCardKey;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LearningQueuePreloadPlan &&
            _stringListsEqual(textCardKeys, other.textCardKeys) &&
            _stringListsEqual(imageCardKeys, other.imageCardKeys) &&
            audioCardKey == other.audioCardKey;
  }

  @override
  int get hashCode {
    return Object.hash(
      _stringListHash(textCardKeys),
      _stringListHash(imageCardKeys),
      audioCardKey,
    );
  }
}

bool _stringListsEqual(List<String> left, List<String> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (var index = 0; index < left.length; index += 1) {
    if (left[index] != right[index]) {
      return false;
    }
  }
  return true;
}

int _stringListHash(List<String> values) {
  return Object.hashAll(values);
}
