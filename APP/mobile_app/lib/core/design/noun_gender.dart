import 'package:flutter/material.dart';

import 'app_colors.dart';

enum NounGender {
  masculine('m'),
  feminine('f'),
  mixed('mf');

  const NounGender(this.code);

  final String code;

  static NounGender? tryParse(String value) {
    return switch (value) {
      'm' => masculine,
      'f' => feminine,
      'mf' => mixed,
      _ => null,
    };
  }

  Color get backgroundColor {
    return switch (this) {
      masculine => AppColors.softMasculineBlue,
      feminine => AppColors.softFemininePink,
      mixed => AppColors.softMasculineBlue,
    };
  }
}
