import 'package:flutter/material.dart';

abstract final class AppMotion {
  static const Duration micro = Duration(milliseconds: 160);
  static const Duration reveal = Duration(milliseconds: 200);
  static const Duration popup = Duration(milliseconds: 220);
  static const Duration cardTransition = Duration(milliseconds: 320);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutQuart;
}
