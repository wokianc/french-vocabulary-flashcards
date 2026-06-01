import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_motion.dart';
import '../app_radii.dart';
import '../app_spacing.dart';

enum AppActionButtonTone { primary, secondary, danger }

class AppActionButton extends StatefulWidget {
  const AppActionButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.tone = AppActionButtonTone.primary,
    super.key,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final AppActionButtonTone tone;

  @override
  State<AppActionButton> createState() => _AppActionButtonState();
}

class _AppActionButtonState extends State<AppActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final colors = _ActionButtonColors.resolve(widget.tone, enabled);

    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: enabled ? widget.onPressed : null,
      child: AnimatedScale(
        duration: AppMotion.micro,
        curve: AppMotion.standard,
        scale: _pressed && enabled ? 0.97 : 1,
        child: Material(
          color: colors.background,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            onHighlightChanged: enabled
                ? (value) => setState(() => _pressed = value)
                : null,
            onTap: widget.onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.touchTarget,
                minWidth: AppSpacing.touchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.icon != null) ...[
                      Icon(widget.icon, size: 18, color: colors.foreground),
                      const SizedBox(width: AppSpacing.gapSmall),
                    ],
                    Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.foreground,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionButtonColors {
  const _ActionButtonColors({
    required this.background,
    required this.foreground,
  });

  final Color background;
  final Color foreground;

  static _ActionButtonColors resolve(AppActionButtonTone tone, bool enabled) {
    if (!enabled) {
      return const _ActionButtonColors(
        background: AppColors.disabledGrey,
        foreground: AppColors.textSecondary,
      );
    }

    return switch (tone) {
      AppActionButtonTone.primary => const _ActionButtonColors(
        background: AppColors.deepNavySurface,
        foreground: AppColors.warmGoldSoft,
      ),
      AppActionButtonTone.secondary => const _ActionButtonColors(
        background: AppColors.warmWhite,
        foreground: AppColors.textPrimaryDark,
      ),
      AppActionButtonTone.danger => const _ActionButtonColors(
        background: AppColors.dangerSoft,
        foreground: AppColors.dangerText,
      ),
    };
  }
}
