import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/models/models.dart';

void main() {
  group('content models', () {
    test('parse server library and card JSON without mixing user state', () {
      final library = Library.fromJson({
        'id': 'default',
        'version': '20260512T120000Z_ab12cd',
        'name': 'Default French Library',
        'created_at': '2026-05-12T12:00:00+00:00',
        'updated_at': '2026-05-12T13:00:00+00:00',
      });
      final card = Card.fromJson({
        'card_key': 'chat_fr',
        'library_id': 'default',
        'word_type': 'noun',
        'french_word': 'chat',
        'zh_translation': 'cat zh',
        'en_translation': 'cat',
        'concept_explanation': 'A common animal noun.',
        'initial_familiarity': 0,
        'archived': false,
      });

      expect(library.id, 'default');
      expect(library.version, '20260512T120000Z_ab12cd');
      expect(card.cardKey, 'chat_fr');
      expect(card.isSupportedWordType, isTrue);
      expect(card.toJson(), isNot(contains('familiarity')));
    });

    test('unknown word_type remains parseable for unsupported-card UI', () {
      final card = Card.fromJson({
        'card_key': 'aller_fr',
        'library_id': 'default',
        'word_type': 'verb',
        'french_word': 'aller',
        'initial_familiarity': 0,
      });

      expect(card.wordType, 'verb');
      expect(card.isSupportedWordType, isFalse);
    });

    test('rejects invalid French card keys and familiarity range', () {
      expect(
        () => Card.fromJson({
          'card_key': 'chat',
          'library_id': 'default',
          'word_type': 'noun',
          'french_word': 'chat',
          'initial_familiarity': 0,
        }),
        throwsFormatException,
      );
      expect(
        () => Card.fromJson({
          'card_key': 'chat_fr',
          'library_id': 'default',
          'word_type': 'noun',
          'french_word': 'chat',
          'initial_familiarity': 11,
        }),
        throwsFormatException,
      );
    });

    test('noun details only accept m f mf gender values', () {
      final details = NounDetails.fromJson({
        'card_key': 'ami_fr',
        'gender': 'mf',
        'masc_singular': 'ami',
        'masc_plural': 'amis',
        'fem_singular': 'amie',
        'fem_plural': 'amies',
      });

      expect(details.gender, Gender.masculineAndFeminine);
      expect(details.gender.value, 'mf');
      expect(
        () => NounDetails.fromJson({
          'card_key': 'ami_fr',
          'gender': 'x',
        }),
        throwsFormatException,
      );
    });

    test('media assets parse M01 JSON and current server asset_role JSON', () {
      final sha256 = List.filled(64, 'a').join();
      final image = MediaAsset.fromJson({
        'id': 'asset-1',
        'card_key': 'chat_fr',
        'type': 'image',
        'index': 2,
        'local_path': 'assets/images/chat-2.jpg',
        'remote_path': 'assets/images/chat-2.jpg',
        'sha256': sha256,
      });
      final exampleAudio = MediaAsset.fromJson({
        'id': 'asset-2',
        'card_key': 'chat_fr',
        'asset_type': 'audio',
        'asset_role': 'example2_audio',
        'asset_index': 2,
        'local_path': 'assets/audio/chat-example2.mp3',
      });

      expect(image.type, MediaAssetType.image);
      expect(image.index, 2);
      expect(exampleAudio.type, MediaAssetType.exampleAudio);
      expect(exampleAudio.index, 2);
    });
  });
}
