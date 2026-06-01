import 'package:flutter/material.dart';
import 'package:french_vocab_mobile/core/design/design.dart';

import '../audio/card_audio_assets.dart';

class CardAudioControls extends StatelessWidget {
  const CardAudioControls({
    required this.audio,
    required this.onPlay,
    this.loadingSlot,
    super.key,
  });

  final CardAudioAssets audio;
  final AudioSlot? loadingSlot;
  final ValueChanged<AudioSlot> onPlay;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sectionGap,
      runSpacing: AppSpacing.gapSmall,
      children: <Widget>[
        _AudioSlotButton(
          key: const ValueKey<String>('word-audio-button'),
          label: 'Word audio',
          slot: AudioSlot.word,
          audioSlot: audio.word,
          loadingSlot: loadingSlot,
          onPlay: onPlay,
        ),
        _AudioSlotButton(
          key: const ValueKey<String>('example1-audio-button'),
          label: 'Example 1 audio',
          slot: AudioSlot.example1,
          audioSlot: audio.example1,
          loadingSlot: loadingSlot,
          onPlay: onPlay,
        ),
        _AudioSlotButton(
          key: const ValueKey<String>('example2-audio-button'),
          label: 'Example 2 audio',
          slot: AudioSlot.example2,
          audioSlot: audio.example2,
          loadingSlot: loadingSlot,
          onPlay: onPlay,
        ),
      ],
    );
  }
}

class _AudioSlotButton extends StatelessWidget {
  const _AudioSlotButton({
    required this.label,
    required this.slot,
    required this.audioSlot,
    required this.loadingSlot,
    required this.onPlay,
    super.key,
  });

  final String label;
  final AudioSlot slot;
  final CardAudioSlot audioSlot;
  final AudioSlot? loadingSlot;
  final ValueChanged<AudioSlot> onPlay;

  @override
  Widget build(BuildContext context) {
    final state = switch ((audioSlot.isPlayable, loadingSlot == slot)) {
      (_, true) => AudioControlState.loading,
      (true, false) => AudioControlState.ready,
      (false, false) => AudioControlState.disabled,
    };

    return AudioControlButton(
      semanticLabel: label,
      state: state,
      onPressed: state == AudioControlState.ready ? () => onPlay(slot) : null,
    );
  }
}
