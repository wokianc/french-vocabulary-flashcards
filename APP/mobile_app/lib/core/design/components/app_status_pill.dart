import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_radii.dart';
import '../app_spacing.dart';
import '../app_text_styles.dart';

enum AppStatusTone {
  neutral,
  success,
  warning,
  danger,
}

class AppStatusPill extends StatelessWidget {
  const AppStatusPill({
    required this.label,
    this.tone = AppStatusTone.neutral,
    super.key,
  });

  final String label;
  final AppStatusTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = _StatusPillColors.resolve(tone);

    return Semantics(
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: AppSpacing.gapSmall,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.foreground,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: 7),
              ),
              const SizedBox(width: AppSpacing.gapSmall),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.smallLabel.copyWith(
                    color: colors.foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPillColors {
  const _StatusPillColors({
    required this.background,
    required this.foreground,
  });

  final Color background;
  final Color foreground;

  static _StatusPillColors resolve(AppStatusTone tone) {
    return switch (tone) {
      AppStatusTone.neutral => const _StatusPillColors(
          background: AppColors.warmWhite,
          foreground: AppColors.textSecondary,
        ),
      AppStatusTone.success => const _StatusPillColors(
          background: AppColors.successSoft,
          foreground: AppColors.successText,
        ),
      AppStatusTone.warning => const _StatusPillColors(
          background: AppColors.warmGoldSoft,
          foreground: AppColors.warningText,
        ),
      AppStatusTone.danger => const _StatusPillColors(
          background: AppColors.dangerSoft,
          foreground: AppColors.dangerText,
        ),
    };
  }
}
