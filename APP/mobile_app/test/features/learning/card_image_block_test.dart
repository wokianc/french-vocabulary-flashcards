import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as model;
import 'package:french_vocab_mobile/features/learning/learning.dart';

void main() {
  testWidgets('keeps a stable no-image placeholder area', (tester) async {
    await tester.pumpWidget(
      _Shell(child: CardImageBlock(images: const [], minHeight: 180)),
    );

    expect(
      find.byKey(const ValueKey<String>('card-image-empty-placeholder')),
      findsOneWidget,
    );
    expect(find.text('No image'), findsOneWidget);
    expect(
      tester.getSize(find.byType(CardImageBlock)).height,
      greaterThanOrEqualTo(180),
    );
  });

  testWidgets('hidden image cover reveals without rendering the file first', (
    tester,
  ) async {
    var revealed = false;

    await tester.pumpWidget(
      _Shell(
        child: CardImageBlock(
          images: [_asset(index: 1, localPath: 'cache/images/chat.jpg')],
          isVisible: false,
          onVisibilityChanged: (isVisible) => revealed = isVisible,
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey<String>('card-image-hidden-cover')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('card-image-file-1')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('card-image-hidden-cover')),
    );
    await tester.pumpAndSettle();

    expect(revealed, isTrue);
    expect(
      find.byKey(const ValueKey<String>('card-image-hidden-cover')),
      findsNothing,
    );
  });

  testWidgets('uses Image.file for non-missing cached image paths', (
    tester,
  ) async {
    await tester.pumpWidget(
      _Shell(
        child: CardImageBlock(
          images: [_asset(index: 1, localPath: 'cache/images/chat.jpg')],
        ),
      ),
    );

    final image = tester.widget<Image>(
      find.byKey(const ValueKey<String>('card-image-file-1')),
    );

    expect(image.image, isA<FileImage>());
    expect((image.image as FileImage).file.path, 'cache/images/chat.jpg');
  });

  testWidgets('vertical paging tracks the current image index', (tester) async {
    var currentIndex = 1;

    await tester.pumpWidget(
      _Shell(
        child: SizedBox(
          height: 220,
          child: CardImageBlock(
            images: [
              _asset(index: 1, localPath: '', isMissing: true),
              _asset(index: 2, localPath: '', isMissing: true),
            ],
            onImageIndexChanged: (index) => currentIndex = index,
            minHeight: 220,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('card-image-page-view')),
      findsOneWidget,
    );

    await tester.drag(
      find.byKey(const ValueKey<String>('card-image-page-view')),
      const Offset(0, -240),
    );
    await tester.pump(const Duration(milliseconds: 450));

    expect(currentIndex, 2);
  });

  testWidgets('missing image asset shows a local placeholder', (tester) async {
    await tester.pumpWidget(
      _Shell(
        child: CardImageBlock(
          images: [_asset(index: 1, localPath: '', isMissing: true)],
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey<String>('card-image-missing-placeholder')),
      findsOneWidget,
    );
    expect(find.text('Image unavailable'), findsOneWidget);
  });
}

class _Shell extends StatelessWidget {
  const _Shell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Center(child: SizedBox(width: 260, child: child)),
      ),
    );
  }
}

model.MediaAsset _asset({
  required int index,
  required String localPath,
  bool isMissing = false,
}) {
  return model.MediaAsset(
    id: 'chat_fr:image:$index',
    cardKey: 'chat_fr',
    type: model.MediaAssetType.image,
    index: index,
    localPath: localPath,
    remotePath: 'assets/images/chat-$index.jpg',
    isMissing: isMissing,
  );
}
