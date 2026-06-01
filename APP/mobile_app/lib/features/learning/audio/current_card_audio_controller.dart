import 'dart:async';

import 'package:french_vocab_mobile/data/repositories/card_repository.dart';
import 'package:just_audio/just_audio.dart';

import 'card_audio_assets.dart';

abstract interface class CurrentCardAudioSource {
  Future<CardAudioAssets> loadForCard(String cardKey);
}

final class RepositoryCurrentCardAudioSource implements CurrentCardAudioSource {
  const RepositoryCurrentCardAudioSource(this._cards);

  final CardRepository _cards;

  @override
  Future<CardAudioAssets> loadForCard(String cardKey) async {
    final examples = await _cards.examplesForCard(cardKey);
    final mediaAssets = await _cards.mediaForCard(cardKey);
    return CardAudioAssets.resolve(
      cardKey: cardKey,
      examples: examples,
      mediaAssets: mediaAssets,
    );
  }
}

abstract interface class AudioPlaybackEngine {
  Future<void> stop();
  Future<void> playLocalFile(String path);
  Future<void> dispose();
}

final class JustAudioPlaybackEngine implements AudioPlaybackEngine {
  JustAudioPlaybackEngine({AudioPlayer? player})
      : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  @override
  Future<void> stop() {
    return _player.stop();
  }

  @override
  Future<void> playLocalFile(String path) async {
    await _player.setFilePath(path);
    await _player.play();
  }

  @override
  Future<void> dispose() {
    return _player.dispose();
  }
}

final class CurrentCardAudioController {
  CurrentCardAudioController({
    required CurrentCardAudioSource source,
    required AudioPlaybackEngine playbackEngine,
  })  : _source = source,
        _playbackEngine = playbackEngine;

  final CurrentCardAudioSource _source;
  final AudioPlaybackEngine _playbackEngine;

  Future<void> _queue = Future<void>.value();

  AudioSlot? loadingSlot;
  Object? lastError;

  Future<CardAudioAssets> loadCurrentCard(String cardKey) {
    return _source.loadForCard(cardKey);
  }

  Future<bool> play(CardAudioAssets audio, AudioSlot slot) {
    final audioSlot = audio.slot(slot);
    if (!audioSlot.isPlayable) {
      return Future<bool>.value(false);
    }

    loadingSlot = slot;
    final result = _settledQueue().then((_) async {
      try {
        await _playbackEngine.stop();
        await _playbackEngine.playLocalFile(audioSlot.localPath);
        lastError = null;
        return true;
      } on Object catch (error) {
        lastError = error;
        return false;
      } finally {
        if (loadingSlot == slot) {
          loadingSlot = null;
        }
      }
    });
    _queue = result.then<void>((_) {});
    return result;
  }

  Future<void> stop() {
    final result = _settledQueue().then((_) async {
      try {
        await _playbackEngine.stop();
        lastError = null;
      } on Object catch (error) {
        lastError = error;
      }
    });
    _queue = result;
    loadingSlot = null;
    return result;
  }

  Future<void> _settledQueue() {
    return _queue.catchError((Object error) {
      lastError = error;
    });
  }

  Future<void> dispose() async {
    await stop();
    await _playbackEngine.dispose();
  }
}
