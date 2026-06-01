import 'package:flutter/services.dart';

class AppHaptics {
  const AppHaptics._();

  static Future<void> selection({required bool enabled}) async {
    if (!enabled) {
      return;
    }
    await HapticFeedback.selectionClick();
  }

  static Future<void> lightImpact({required bool enabled}) async {
    if (!enabled) {
      return;
    }
    await HapticFeedback.lightImpact();
  }
}
