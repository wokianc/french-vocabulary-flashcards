import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as model;
import 'package:french_vocab_mobile/features/learning/audio/card_audio_assets.dart';
import 'package:french_vocab_mobile/features/learning/presentation/card_audio_controls.dart';

void main() {
  testWidgets('renders enabled, loading, and disabled audio states', (
    tester,
  ) async {
    final tapped = <AudioSlot>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: CardAudioControls(
            audio: _audio(),
            loadingSlot: AudioSlot.example1,
            onPlay: tapped.add,
          ),
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey<String>('word-audio-button')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
    expect(find.byIcon(Icons.hourglass_empty_rounded), findsOneWidget);
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('word-audio-button')));
    await tester.tap(
      find.byKey(const ValueKey<String>('example1-audio-button')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('example2-audio-button')),
    );

    expect(tapped, [AudioSlot.word]);
  });
}

CardAudioAssets _audio() {
  return CardAudioAssets.resolve(
    cardKey: 'chat_fr',
    examples: const [
      model.Example(id: 'chat_fr:1', cardKey: 'chat_fr', exampleIndex: 1),
      model.Example(id: 'chat_fr:2', cardKey: 'chat_fr', exampleIndex: 2),
    ],
    mediaAssets: const [
      model.MediaAsset(
        id: 'chat_fr:word_audio:0',
        cardKey: 'chat_fr',
        type: model.MediaAssetType.wordAudio,
        localPath: '/tmp/chat-word.mp3',
      ),
      model.MediaAsset(
        id: 'chat_fr:example_audio:1',
        cardKey: 'chat_fr',
        type: model.MediaAssetType.exampleAudio,
        index: 1,
        localPath: '/tmp/chat-example-1.mp3',
      ),
      model.MediaAsset(
        id: 'chat_fr:example_audio:2',
        cardKey: 'chat_fr',
        type: model.MediaAssetType.exampleAudio,
        index: 2,
        localPath: '',
        isMissing: true,
      ),
    ],
  );
}
