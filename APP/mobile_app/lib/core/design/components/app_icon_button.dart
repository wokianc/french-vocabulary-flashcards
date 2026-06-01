import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_spacing.dart';

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.enabledColor,
    this.disabledColor,
    super.key,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final Color? enabledColor;
  final Color? disabledColor;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;

    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      enabled: enabled,
      label: semanticLabel,
      onTap: enabled ? onPressed : null,
      child: SizedBox.square(
        dimension: AppSpacing.touchTarget,
        child: IconButton(
          tooltip: semanticLabel,
          onPressed: onPressed,
          color: enabledColor ?? Theme.of(context).iconTheme.color,
          disabledColor: disabledColor ?? AppColors.disabledGrey,
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            minimumSize: const Size.square(AppSpacing.touchTarget),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: Icon(icon),
        ),
      ),
    );
  }
}
