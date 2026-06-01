import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;

final class LearningImagePreloader {
  const LearningImagePreloader();

  static const int defaultLookAheadCards = 2;

  Future<void> preloadNextCardImages({
    required BuildContext context,
    required List<models.Card> cards,
    required Map<String, List<models.MediaAsset>> mediaByCardKey,
    required int currentIndex,
    int lookAheadCards = defaultLookAheadCards,
  }) async {
    final assets = firstPageVisibleImageAssets(
      cards: cards,
      mediaByCardKey: mediaByCardKey,
      currentIndex: currentIndex,
      lookAheadCards: lookAheadCards,
    );
    if (assets.isEmpty) {
      return;
    }

    await Future.wait<void>([
      for (final asset in assets)
        precacheImage(
          FileImage(File(asset.localPath)),
          context,
          onError: (_, __) {},
        ),
    ], eagerError: false);
  }

  List<models.MediaAsset> firstPageVisibleImageAssets({
    required List<models.Card> cards,
    required Map<String, List<models.MediaAsset>> mediaByCardKey,
    required int currentIndex,
    int lookAheadCards = defaultLookAheadCards,
  }) {
    final startIndex = math.max(0, currentIndex);
    if (lookAheadCards < 0 || startIndex >= cards.length) {
      return const <models.MediaAsset>[];
    }

    final endIndex = math.min(cards.length, startIndex + lookAheadCards + 1);
    final result = <models.MediaAsset>[];
    for (var index = startIndex; index < endIndex; index += 1) {
      final card = cards[index];
      final assets = [...?mediaByCardKey[card.cardKey]]
        ..sort(_compareMediaAssetOrder);
      final image = _firstWhereOrNull(
        assets,
        (asset) => asset.cardKey == card.cardKey && _isPreloadableImage(asset),
      );
      if (image != null) {
        result.add(image);
      }
    }
    return List<models.MediaAsset>.unmodifiable(result);
  }

  static int _compareMediaAssetOrder(
    models.MediaAsset left,
    models.MediaAsset right,
  ) {
    final byIndex = (left.index ?? 0).compareTo(right.index ?? 0);
    if (byIndex != 0) {
      return byIndex;
    }
    return left.id.compareTo(right.id);
  }

  static bool _isPreloadableImage(models.MediaAsset asset) {
    return asset.type == models.MediaAssetType.image &&
        !asset.isMissing &&
        asset.localPath.trim().isNotEmpty;
  }
}

T? _firstWhereOrNull<T>(Iterable<T> items, bool Function(T item) test) {
  for (final item in items) {
    if (test(item)) {
      return item;
    }
  }
  return null;
}
