import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as model;
import 'package:french_vocab_mobile/features/learning/audio/card_audio_assets.dart';
import 'package:french_vocab_mobile/features/learning/audio/current_card_audio_controller.dart';

void main() {
  group('CurrentCardAudioController', () {
    test('loads audio for the requested current card only', () async {
      final source = FakeAudioSource(
        mediaAssets: const [
          model.MediaAsset(
            id: 'chat_fr:word_audio:0',
            cardKey: 'chat_fr',
            type: model.MediaAssetType.wordAudio,
            localPath: '/tmp/chat.mp3',
          ),
        ],
      );
      final controller = CurrentCardAudioController(
        source: source,
        playbackEngine: FakePlaybackEngine(),
      );

      final audio = await controller.loadCurrentCard('chat_fr');

      expect(audio.word.localPath, '/tmp/chat.mp3');
      expect(source.requestedCardKeys, ['chat_fr']);
    });

    test('plays word and example audio through the playback engine', () async {
      final engine = FakePlaybackEngine();
      final controller = CurrentCardAudioController(
        source: FakeAudioSource(),
        playbackEngine: engine,
      );
      final audio = _audio();

      expect(await controller.play(audio, AudioSlot.word), isTrue);
      expect(await controller.play(audio, AudioSlot.example1), isTrue);

      expect(engine.calls, [
        'stop',
        'play:/tmp/chat-word.mp3',
        'stop',
        'play:/tmp/chat-example-1.mp3',
      ]);
    });

    test('does not call playback engine for disabled audio', () async {
      final engine = FakePlaybackEngine();
      final controller = CurrentCardAudioController(
        source: FakeAudioSource(),
        playbackEngine: engine,
      );
      final audio = _audio(wordPath: '');

      expect(await controller.play(audio, AudioSlot.word), isFalse);
      expect(engine.calls, isEmpty);
    });

    test(
      'rapid clicks are serialized and do not surface player failures',
      () async {
        final engine = FakePlaybackEngine(failFirstPlay: true);
        final controller = CurrentCardAudioController(
          source: FakeAudioSource(),
          playbackEngine: engine,
        );
        final audio = _audio();

        final first = controller.play(audio, AudioSlot.word);
        final second = controller.play(audio, AudioSlot.example1);

        expect(await first, isFalse);
        expect(await second, isTrue);
        expect(engine.calls, [
          'stop',
          'play:/tmp/chat-word.mp3',
          'stop',
          'play:/tmp/chat-example-1.mp3',
        ]);
      },
    );

    test('failed explicit stop does not poison later playback', () async {
      final engine = FakePlaybackEngine(failNextStop: true);
      final controller = CurrentCardAudioController(
        source: FakeAudioSource(),
        playbackEngine: engine,
      );
      final audio = _audio();

      await controller.stop();

      expect(controller.lastError, isA<StateError>());
      expect(await controller.play(audio, AudioSlot.word), isTrue);
      expect(engine.calls, ['stop', 'stop', 'play:/tmp/chat-word.mp3']);
    });
  });
}

CardAudioAssets _audio({String wordPath = '/tmp/chat-word.mp3'}) {
  return CardAudioAssets.resolve(
    cardKey: 'chat_fr',
    examples: const [
      model.Example(id: 'chat_fr:1', cardKey: 'chat_fr', exampleIndex: 1),
    ],
    mediaAssets: [
      model.MediaAsset(
        id: 'chat_fr:word_audio:0',
        cardKey: 'chat_fr',
        type: model.MediaAssetType.wordAudio,
        localPath: wordPath,
        isMissing: wordPath.isEmpty,
      ),
      const model.MediaAsset(
        id: 'chat_fr:example_audio:1',
        cardKey: 'chat_fr',
        type: model.MediaAssetType.exampleAudio,
        index: 1,
        localPath: '/tmp/chat-example-1.mp3',
      ),
    ],
  );
}

final class FakeAudioSource implements CurrentCardAudioSource {
  FakeAudioSource({this.examples = const [], this.mediaAssets = const []});

  final List<model.Example> examples;
  final List<model.MediaAsset> mediaAssets;
  final List<String> requestedCardKeys = [];

  @override
  Future<CardAudioAssets> loadForCard(String cardKey) async {
    requestedCardKeys.add(cardKey);
    return CardAudioAssets.resolve(
      cardKey: cardKey,
      examples: examples,
      mediaAssets: mediaAssets,
    );
  }
}

final class FakePlaybackEngine implements AudioPlaybackEngine {
  FakePlaybackEngine({
    this.failFirstPlay = false,
    this.failNextStop = false,
  });

  final bool failFirstPlay;
  bool failNextStop;
  final List<String> calls = [];
  var _playCount = 0;

  @override
  Future<void> playLocalFile(String path) async {
    calls.add('play:$path');
    _playCount += 1;
    if (failFirstPlay && _playCount == 1) {
      throw StateError('player failed');
    }
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    if (failNextStop) {
      failNextStop = false;
      throw StateError('stop failed');
    }
  }

  @override
  Future<void> dispose() async {}
}
