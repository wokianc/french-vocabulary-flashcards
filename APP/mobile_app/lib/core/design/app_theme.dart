import 'package:flutter/material.dart';
import 'package:french_vocab_mobile/core/design/app_colors.dart';
import 'package:french_vocab_mobile/core/design/app_radii.dart';
import 'package:french_vocab_mobile/core/design/app_spacing.dart';
import 'package:french_vocab_mobile/core/design/app_text_styles.dart';

class AppTheme {
  const AppTheme._();

  static ThemeData navyTheme() => dark;

  static ThemeData get light {
    return _build(
      brightness: Brightness.light,
      scaffoldBackground: AppColors.warmWhite,
      surface: AppColors.warmWhite,
      onSurface: AppColors.textPrimaryDark,
    );
  }

  static ThemeData get dark {
    return _build(
      brightness: Brightness.dark,
      scaffoldBackground: AppColors.appBackgroundNavy,
      surface: AppColors.deepNavySurface,
      onSurface: AppColors.textPrimaryLight,
    );
  }

  static ThemeData _build({
    required Brightness brightness,
    required Color scaffoldBackground,
    required Color surface,
    required Color onSurface,
  }) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: AppColors.champagneGold,
      onPrimary: AppColors.appBackgroundNavy,
      secondary: AppColors.warmGoldSoft,
      onSecondary: AppColors.textPrimaryDark,
      error: AppColors.dangerText,
      onError: AppColors.warmWhite,
      surface: surface,
      onSurface: onSurface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      visualDensity: VisualDensity.standard,
      textTheme: TextTheme(
        headlineLarge: brightness == Brightness.dark
            ? AppTextStyles.frenchWordLight
            : AppTextStyles.frenchWordDark,
        headlineSmall: brightness == Brightness.dark
            ? AppTextStyles.frenchWordLight.copyWith(fontSize: 24)
            : AppTextStyles.frenchWordDark.copyWith(fontSize: 24),
        titleMedium: brightness == Brightness.dark
            ? AppTextStyles.translationDark.copyWith(
                color: AppColors.textPrimaryLight,
                fontSize: 17,
              )
            : AppTextStyles.translationDark,
        bodyMedium: brightness == Brightness.dark
            ? AppTextStyles.conceptDark.copyWith(
                color: AppColors.textPrimaryLight,
                fontSize: 14,
              )
            : AppTextStyles.conceptDark,
        bodySmall: AppTextStyles.smallLabel.copyWith(
          color: brightness == Brightness.dark
              ? AppColors.disabledGrey
              : AppColors.textSecondary,
        ),
        labelSmall: AppTextStyles.smallLabel,
      ),
      iconTheme: IconThemeData(
        color: brightness == Brightness.dark
            ? AppColors.warmGoldSoft
            : AppColors.navySurfaceLight,
        size: 22,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: brightness == Brightness.dark
              ? AppColors.warmGoldSoft
              : AppColors.navySurfaceLight,
          minimumSize: const Size.square(AppSpacing.minTouchTarget),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(
            AppSpacing.touchTarget,
            AppSpacing.touchTarget,
          ),
          backgroundColor: AppColors.deepNavySurface,
          foregroundColor: AppColors.warmGoldSoft,
          disabledBackgroundColor: AppColors.disabledGrey,
          disabledForegroundColor: AppColors.textSecondary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.dark
            ? AppColors.navySurfaceLight
            : AppColors.warmWhite,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.medium),
          borderSide: const BorderSide(color: AppColors.subtleSeparator),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.medium),
          borderSide: const BorderSide(color: AppColors.subtleSeparator),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.medium),
          borderSide: const BorderSide(
            color: AppColors.champagneGold,
            width: 1.4,
          ),
        ),
      ),
    );
  }
}
