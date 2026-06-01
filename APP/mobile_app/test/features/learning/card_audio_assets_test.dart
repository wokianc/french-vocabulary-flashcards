import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as model;
import 'package:french_vocab_mobile/features/learning/audio/card_audio_assets.dart';

void main() {
  group('CardAudioAssets', () {
    test(
      'resolves playable word and example audio from current card media',
      () {
        final audio = CardAudioAssets.resolve(
          cardKey: 'chat_fr',
          examples: const [
            model.Example(
              id: 'chat_fr:1',
              cardKey: 'chat_fr',
              exampleIndex: 1,
              fr: 'Le chat dort.',
            ),
            model.Example(
              id: 'chat_fr:2',
              cardKey: 'chat_fr',
              exampleIndex: 2,
              fr: 'Le chat mange.',
            ),
          ],
          mediaAssets: const [
            model.MediaAsset(
              id: 'chat_fr:word_audio:0',
              cardKey: 'chat_fr',
              type: model.MediaAssetType.wordAudio,
              index: null,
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
              localPath: '/tmp/chat-example-2.mp3',
            ),
          ],
        );

        expect(audio.word.isPlayable, isTrue);
        expect(audio.word.localPath, '/tmp/chat-word.mp3');
        expect(audio.example1.isPlayable, isTrue);
        expect(audio.example1.localPath, '/tmp/chat-example-1.mp3');
        expect(audio.example2.isPlayable, isTrue);
        expect(audio.example2.localPath, '/tmp/chat-example-2.mp3');
      },
    );

    test('keeps missing audio visible but disabled', () {
      final audio = CardAudioAssets.resolve(
        cardKey: 'chien_fr',
        examples: const [
          model.Example(id: 'chien_fr:1', cardKey: 'chien_fr', exampleIndex: 1),
        ],
        mediaAssets: const [
          model.MediaAsset(
            id: 'chien_fr:word_audio:0',
            cardKey: 'chien_fr',
            type: model.MediaAssetType.wordAudio,
            index: null,
            localPath: '',
            isMissing: true,
          ),
          model.MediaAsset(
            id: 'chien_fr:example_audio:1',
            cardKey: 'chien_fr',
            type: model.MediaAssetType.exampleAudio,
            index: 1,
            localPath: '',
            isMissing: true,
          ),
        ],
      );

      expect(audio.word.state, AudioSlotAvailability.missing);
      expect(audio.word.isPlayable, isFalse);
      expect(audio.example1.state, AudioSlotAvailability.missing);
      expect(audio.example1.isPlayable, isFalse);
      expect(audio.example2.state, AudioSlotAvailability.missing);
    });

    test('uses explicit example audio asset id before index fallback', () {
      final audio = CardAudioAssets.resolve(
        cardKey: 'livre_fr',
        examples: const [
          model.Example(
            id: 'livre_fr:1',
            cardKey: 'livre_fr',
            exampleIndex: 1,
            audioAssetId: 'custom-example-audio',
          ),
        ],
        mediaAssets: const [
          model.MediaAsset(
            id: 'livre_fr:example_audio:1',
            cardKey: 'livre_fr',
            type: model.MediaAssetType.exampleAudio,
            index: 1,
            localPath: '/tmp/index-fallback.mp3',
          ),
          model.MediaAsset(
            id: 'custom-example-audio',
            cardKey: 'livre_fr',
            type: model.MediaAssetType.exampleAudio,
            index: 1,
            localPath: '/tmp/custom.mp3',
          ),
        ],
      );

      expect(audio.example1.localPath, '/tmp/custom.mp3');
    });
  });
}
