import 'package:french_vocab_mobile/data/models/models.dart';
import 'package:french_vocab_mobile/data/repositories/repositories.dart';

final class CardImageDisplayState {
  const CardImageDisplayState({
    required this.cardKey,
    required this.images,
    required this.currentImageIndex,
    required this.isImageVisible,
  });

  final String cardKey;
  final List<MediaAsset> images;
  final int currentImageIndex;
  final bool isImageVisible;

  bool get hasImages => images.isNotEmpty;
}

final class CardImageDisplayController {
  const CardImageDisplayController({
    required CardRepository cardRepository,
    required ImageStateRepository imageStateRepository,
    required VisibilityRepository visibilityRepository,
  })  : _cardRepository = cardRepository,
        _imageStateRepository = imageStateRepository,
        _visibilityRepository = visibilityRepository;

  final CardRepository _cardRepository;
  final ImageStateRepository _imageStateRepository;
  final VisibilityRepository _visibilityRepository;

  Future<CardImageDisplayState> load({
    required String userId,
    required String cardKey,
  }) async {
    final media = await _cardRepository.mediaForCard(cardKey);
    final images = _firstFourImages(media);
    final visibility = await _visibilityRepository.visibilityForCard(
      userId: userId,
      cardKey: cardKey,
    );
    final persistedIndex = await _imageStateRepository.currentImageIndex(
      userId: userId,
      cardKey: cardKey,
    );

    return CardImageDisplayState(
      cardKey: requireFrenchCardKey(cardKey),
      images: images,
      currentImageIndex: _clampedImageIndex(
        persistedIndex ?? 1,
        imageCount: images.length,
      ),
      isImageVisible: visibility[ElementKeys.imageBlock] ?? true,
    );
  }
}

List<MediaAsset> _firstFourImages(List<MediaAsset> media) {
  final images = media
      .where((asset) => asset.type == MediaAssetType.image)
      .toList(growable: false);
  final sorted = [...images]..sort((left, right) {
      final byIndex = (left.index ?? 999).compareTo(right.index ?? 999);
      if (byIndex != 0) {
        return byIndex;
      }
      return left.id.compareTo(right.id);
    });
  return sorted.take(4).toList(growable: false);
}

int _clampedImageIndex(int index, {required int imageCount}) {
  if (imageCount == 0) {
    return 1;
  }
  if (index < 1) {
    return 1;
  }
  if (index > imageCount) {
    return imageCount;
  }
  return index;
}
