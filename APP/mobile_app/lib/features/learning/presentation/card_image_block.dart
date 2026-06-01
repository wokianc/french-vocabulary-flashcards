import 'dart:io';

import 'package:flutter/material.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/models/models.dart';

class CardImageBlock extends StatefulWidget {
  const CardImageBlock({
    required this.images,
    this.initialImageIndex = 1,
    this.isVisible = true,
    this.onImageIndexChanged,
    this.onVisibilityChanged,
    this.minHeight = 160,
    super.key,
  });

  final List<MediaAsset> images;
  final int initialImageIndex;
  final bool isVisible;
  final ValueChanged<int>? onImageIndexChanged;
  final ValueChanged<bool>? onVisibilityChanged;
  final double minHeight;

  @override
  State<CardImageBlock> createState() => _CardImageBlockState();
}

class _CardImageBlockState extends State<CardImageBlock> {
  late PageController _pageController;
  late int _currentImageIndex;
  late bool _isVisible;

  List<MediaAsset> get _images => _firstFourImages(widget.images);

  @override
  void initState() {
    super.initState();
    _currentImageIndex = _clampedIndex(widget.initialImageIndex);
    _isVisible = widget.isVisible;
    _pageController = PageController(initialPage: _currentImageIndex - 1);
  }

  @override
  void didUpdateWidget(covariant CardImageBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextIndex = _clampedIndex(widget.initialImageIndex);
    _isVisible = widget.isVisible;
    if (nextIndex != _currentImageIndex ||
        !_sameImageIds(oldWidget.images, widget.images)) {
      _currentImageIndex = nextIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pageController.hasClients) {
          return;
        }
        _pageController.jumpToPage(_currentImageIndex - 1);
      });
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Card image block',
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: widget.minHeight),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.large),
          child: DecoratedBox(
            decoration: const BoxDecoration(color: AppColors.deepNavySurface),
            child: SizedBox(
              height: widget.minHeight,
              width: double.infinity,
              child: AnimatedSwitcher(
                duration: AppMotion.reveal,
                switchInCurve: AppMotion.standard,
                switchOutCurve: AppMotion.standard,
                child: _content(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content() {
    if (!_isVisible) {
      return _HiddenImageCover(
        key: const ValueKey<String>('card-image-hidden-cover'),
        onReveal: _reveal,
      );
    }

    final images = _images;
    if (images.isEmpty) {
      return const _ImagePlaceholder(
        key: ValueKey<String>('card-image-empty-placeholder'),
        icon: Icons.image_outlined,
        label: 'No image',
      );
    }

    return PageView.builder(
      key: const ValueKey<String>('card-image-page-view'),
      controller: _pageController,
      scrollDirection: Axis.vertical,
      physics: const PageScrollPhysics(),
      itemCount: images.length,
      onPageChanged: (page) {
        final index = page + 1;
        if (index == _currentImageIndex) {
          return;
        }
        setState(() => _currentImageIndex = index);
        widget.onImageIndexChanged?.call(index);
      },
      itemBuilder: (context, page) {
        return _CardImagePane(
          key: ValueKey<String>('card-image-pane-${page + 1}'),
          asset: images[page],
        );
      },
    );
  }

  void _reveal() {
    setState(() => _isVisible = true);
    widget.onVisibilityChanged?.call(true);
  }

  int _clampedIndex(int index) {
    final count = _images.length;
    if (count == 0) {
      return 1;
    }
    if (index < 1) {
      return 1;
    }
    if (index > count) {
      return count;
    }
    return index;
  }
}

class _CardImagePane extends StatelessWidget {
  const _CardImagePane({required this.asset, super.key});

  final MediaAsset asset;

  @override
  Widget build(BuildContext context) {
    if (asset.isMissing || asset.localPath.isEmpty) {
      return const _ImagePlaceholder(
        key: ValueKey<String>('card-image-missing-placeholder'),
        icon: Icons.broken_image_outlined,
        label: 'Image unavailable',
      );
    }

    return ColoredBox(
      color: AppColors.deepNavySurface,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gapSmall),
        child: Image.file(
          File(asset.localPath),
          key: ValueKey<String>('card-image-file-${asset.index ?? 0}'),
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return const _ImagePlaceholder(
              key: ValueKey<String>('card-image-file-error-placeholder'),
              icon: Icons.broken_image_outlined,
              label: 'Image unavailable',
            );
          },
        ),
      ),
    );
  }
}

class _HiddenImageCover extends StatelessWidget {
  const _HiddenImageCover({required this.onReveal, super.key});

  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.deepNavySurface,
      child: InkWell(
        onTap: onReveal,
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.visibility_off_outlined,
                color: AppColors.warmGoldSoft,
                size: 30,
              ),
              SizedBox(height: AppSpacing.gapSmall),
              Text(
                'Tap to reveal image',
                style: TextStyle(
                  color: AppColors.textPrimaryLight,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({required this.icon, required this.label, super.key});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.navySurfaceLight,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, color: AppColors.warmGoldSoft, size: 30),
            const SizedBox(height: AppSpacing.gapSmall),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textPrimaryLight,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
              ),
            ),
          ],
        ),
      ),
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

bool _sameImageIds(List<MediaAsset> left, List<MediaAsset> right) {
  final leftIds = _firstFourImages(left).map((asset) => asset.id).join('|');
  final rightIds = _firstFourImages(right).map((asset) => asset.id).join('|');
  return leftIds == rightIds;
}
