import 'package:french_vocab_mobile/data/models/models.dart' as model;

enum AudioSlot { word, example1, example2 }

enum AudioSlotAvailability { ready, missing }

final class CardAudioSlot {
  const CardAudioSlot._({required this.slot, required this.state, this.asset});

  factory CardAudioSlot.fromAsset({
    required AudioSlot slot,
    model.MediaAsset? asset,
  }) {
    if (asset == null || asset.isMissing || asset.localPath.trim().isEmpty) {
      return CardAudioSlot._(
        slot: slot,
        state: AudioSlotAvailability.missing,
        asset: asset,
      );
    }
    return CardAudioSlot._(
      slot: slot,
      state: AudioSlotAvailability.ready,
      asset: asset,
    );
  }

  final AudioSlot slot;
  final AudioSlotAvailability state;
  final model.MediaAsset? asset;

  bool get isPlayable => state == AudioSlotAvailability.ready;
  String get localPath => asset?.localPath ?? '';
}

final class CardAudioAssets {
  const CardAudioAssets._({
    required this.cardKey,
    required this.word,
    required this.example1,
    required this.example2,
  });

  final String cardKey;
  final CardAudioSlot word;
  final CardAudioSlot example1;
  final CardAudioSlot example2;

  static CardAudioAssets resolve({
    required String cardKey,
    required List<model.Example> examples,
    required List<model.MediaAsset> mediaAssets,
  }) {
    final normalizedCardKey = model.requireFrenchCardKey(cardKey);
    final cardExamples = examples
        .where((example) => example.cardKey == normalizedCardKey)
        .toList(growable: false);
    final cardMedia = mediaAssets
        .where((asset) => asset.cardKey == normalizedCardKey)
        .toList(growable: false);

    return CardAudioAssets._(
      cardKey: normalizedCardKey,
      word: CardAudioSlot.fromAsset(
        slot: AudioSlot.word,
        asset: _firstWhereOrNull(
          cardMedia,
          (asset) => asset.type == model.MediaAssetType.wordAudio,
        ),
      ),
      example1: CardAudioSlot.fromAsset(
        slot: AudioSlot.example1,
        asset: _exampleAsset(cardExamples, cardMedia, 1),
      ),
      example2: CardAudioSlot.fromAsset(
        slot: AudioSlot.example2,
        asset: _exampleAsset(cardExamples, cardMedia, 2),
      ),
    );
  }

  CardAudioSlot slot(AudioSlot slot) {
    return switch (slot) {
      AudioSlot.word => word,
      AudioSlot.example1 => example1,
      AudioSlot.example2 => example2,
    };
  }
}

model.MediaAsset? _exampleAsset(
  List<model.Example> examples,
  List<model.MediaAsset> mediaAssets,
  int exampleIndex,
) {
  final example = _firstWhereOrNull(
    examples,
    (item) => item.exampleIndex == exampleIndex,
  );
  final explicitAssetId = example?.audioAssetId;
  if (explicitAssetId != null && explicitAssetId.isNotEmpty) {
    final explicit = _firstWhereOrNull(
      mediaAssets,
      (asset) => asset.id == explicitAssetId,
    );
    if (explicit != null) {
      return explicit;
    }
  }

  return _firstWhereOrNull(
    mediaAssets,
    (asset) => _matchesExampleAudio(asset, exampleIndex),
  );
}

bool _matchesExampleAudio(model.MediaAsset asset, int exampleIndex) {
  if (asset.type != model.MediaAssetType.exampleAudio) {
    return false;
  }
  if (asset.index == exampleIndex) {
    return true;
  }
  return asset.id.contains(':example${exampleIndex}_audio:');
}

T? _firstWhereOrNull<T>(Iterable<T> items, bool Function(T item) test) {
  for (final item in items) {
    if (test(item)) {
      return item;
    }
  }
  return null;
}
