import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_radii.dart';
import '../app_spacing.dart';
import '../noun_gender.dart';

class AppGenderCardSurface extends StatelessWidget {
  const AppGenderCardSurface({
    required this.gender,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.gapMedium),
    super.key,
  });

  final NounGender gender;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: key,
      decoration: BoxDecoration(
        color: gender == NounGender.mixed ? null : gender.backgroundColor,
        gradient: gender == NounGender.mixed
            ? const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  AppColors.softMixedBluePinkLeft,
                  AppColors.softFemininePink,
                  AppColors.softMixedBluePinkRight,
                ],
                stops: [0, 0.52, 1],
              )
            : null,
        borderRadius: BorderRadius.circular(AppRadii.large),
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}
