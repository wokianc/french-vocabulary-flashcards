import 'package:flutter/material.dart';

import '../app_colors.dart';
import 'app_icon_button.dart';

enum AudioControlState {
  ready,
  loading,
  disabled,
}

class AudioControlButton extends StatelessWidget {
  const AudioControlButton({
    required this.semanticLabel,
    required this.state,
    this.onPressed,
    this.enabledColor = AppColors.champagneGold,
    this.disabledColor = AppColors.disabledGrey,
    super.key,
  });

  final String semanticLabel;
  final AudioControlState state;
  final VoidCallback? onPressed;
  final Color enabledColor;
  final Color disabledColor;

  @override
  Widget build(BuildContext context) {
    final enabled = state == AudioControlState.ready && onPressed != null;
    final label = switch (state) {
      AudioControlState.ready => semanticLabel,
      AudioControlState.loading => '$semanticLabel loading',
      AudioControlState.disabled => '$semanticLabel unavailable',
    };
    final icon = switch (state) {
      AudioControlState.ready => Icons.volume_up_rounded,
      AudioControlState.loading => Icons.hourglass_empty_rounded,
      AudioControlState.disabled => Icons.volume_off_rounded,
    };

    return AppIconButton(
      icon: icon,
      semanticLabel: label,
      onPressed: enabled ? onPressed : null,
      enabledColor: enabledColor,
      disabledColor: disabledColor,
    );
  }
}
