import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class AppTextStyles {
  static const TextStyle frenchWordDark = TextStyle(
    color: AppColors.textPrimaryDark,
    fontSize: 34,
    fontWeight: FontWeight.w700,
    height: 1.08,
  );

  static const TextStyle frenchWordLight = TextStyle(
    color: AppColors.textPrimaryLight,
    fontSize: 34,
    fontWeight: FontWeight.w700,
    height: 1.08,
  );

  static const TextStyle translationDark = TextStyle(
    color: AppColors.textPrimaryDark,
    fontSize: 22,
    fontWeight: FontWeight.w500,
    height: 1.18,
  );

  static const TextStyle conceptDark = TextStyle(
    color: AppColors.textPrimaryDark,
    fontSize: 17,
    fontWeight: FontWeight.w400,
    height: 1.3,
  );

  static const TextStyle exampleFrenchDark = TextStyle(
    color: AppColors.textPrimaryDark,
    fontSize: 20,
    fontWeight: FontWeight.w500,
    height: 1.25,
  );

  static const TextStyle exampleTranslationDark = TextStyle(
    color: AppColors.textSecondary,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.3,
  );

  static const TextStyle smallLabel = TextStyle(
    color: AppColors.textSecondary,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: 0,
  );

  static const TextStyle familiarity = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1,
    letterSpacing: 0,
  );
}
