import 'dart:async';

import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_haptics.dart';
import '../app_motion.dart';
import '../app_radii.dart';
import '../app_spacing.dart';
import '../app_text_styles.dart';

class FamiliarityRatingBar extends StatelessWidget {
  const FamiliarityRatingBar({
    required this.selectedValue,
    required this.onSelected,
    this.enabled = true,
    this.hapticsEnabled = true,
    this.surfaceColor,
    this.buttonColor,
    this.borderColor,
    this.foregroundColor,
    this.selectedForegroundColor,
    this.selectedBackgroundColor,
    super.key,
  }) : assert(
          selectedValue == null || (selectedValue >= 1 && selectedValue <= 10),
        );

  final int? selectedValue;
  final ValueChanged<int>? onSelected;
  final bool enabled;
  final bool hapticsEnabled;
  final Color? surfaceColor;
  final Color? buttonColor;
  final Color? borderColor;
  final Color? foregroundColor;
  final Color? selectedForegroundColor;
  final Color? selectedBackgroundColor;

  @override
  Widget build(BuildContext context) {
    final canSelect = enabled && onSelected != null;

    return Semantics(
      label: 'Familiarity rating',
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppSpacing.familiarityBarMinHeight,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: surfaceColor ?? AppColors.deepNavySurface,
            borderRadius: BorderRadius.circular(AppRadii.large),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.gapSmall),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _FamiliarityRow(
                  key: const ValueKey<String>('familiarity-row-1'),
                  values: const [1, 2, 3, 4, 5],
                  selectedValue: selectedValue,
                  enabled: canSelect,
                  hapticsEnabled: hapticsEnabled,
                  buttonColor: buttonColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  selectedForegroundColor: selectedForegroundColor,
                  selectedBackgroundColor: selectedBackgroundColor,
                  onSelected: onSelected,
                ),
                const SizedBox(height: AppSpacing.gapSmall),
                _FamiliarityRow(
                  key: const ValueKey<String>('familiarity-row-2'),
                  values: const [6, 7, 8, 9, 10],
                  selectedValue: selectedValue,
                  enabled: canSelect,
                  hapticsEnabled: hapticsEnabled,
                  buttonColor: buttonColor,
                  borderColor: borderColor,
                  foregroundColor: foregroundColor,
                  selectedForegroundColor: selectedForegroundColor,
                  selectedBackgroundColor: selectedBackgroundColor,
                  onSelected: onSelected,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FamiliarityRow extends StatelessWidget {
  const _FamiliarityRow({
    required this.values,
    required this.selectedValue,
    required this.enabled,
    required this.hapticsEnabled,
    required this.buttonColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.selectedForegroundColor,
    required this.selectedBackgroundColor,
    required this.onSelected,
    super.key,
  });

  final List<int> values;
  final int? selectedValue;
  final bool enabled;
  final bool hapticsEnabled;
  final Color? buttonColor;
  final Color? borderColor;
  final Color? foregroundColor;
  final Color? selectedForegroundColor;
  final Color? selectedBackgroundColor;
  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final value in values) ...[
          Expanded(
            child: _FamiliarityButton(
              value: value,
              selected: selectedValue == value,
              enabled: enabled,
              hapticsEnabled: hapticsEnabled,
              buttonColor: buttonColor,
              borderColor: borderColor,
              foregroundColor: foregroundColor,
              selectedForegroundColor: selectedForegroundColor,
              selectedBackgroundColor: selectedBackgroundColor,
              onSelected: onSelected,
            ),
          ),
          if (value != values.last) const SizedBox(width: AppSpacing.gapSmall),
        ],
      ],
    );
  }
}

class _FamiliarityButton extends StatefulWidget {
  const _FamiliarityButton({
    required this.value,
    required this.selected,
    required this.enabled,
    required this.hapticsEnabled,
    required this.buttonColor,
    required this.borderColor,
    required this.foregroundColor,
    required this.selectedForegroundColor,
    required this.selectedBackgroundColor,
    required this.onSelected,
  });

  final int value;
  final bool selected;
  final bool enabled;
  final bool hapticsEnabled;
  final Color? buttonColor;
  final Color? borderColor;
  final Color? foregroundColor;
  final Color? selectedForegroundColor;
  final Color? selectedBackgroundColor;
  final ValueChanged<int>? onSelected;

  @override
  State<_FamiliarityButton> createState() => _FamiliarityButtonState();
}

class _FamiliarityButtonState extends State<_FamiliarityButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final foreground = widget.selected
        ? widget.selectedForegroundColor ?? AppColors.appBackgroundNavy
        : widget.foregroundColor ?? AppColors.warmGoldSoft;
    final background = widget.selected
        ? widget.selectedBackgroundColor ?? AppColors.champagneGold
        : widget.buttonColor ?? AppColors.navySurfaceLight;

    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      enabled: widget.enabled,
      selected: widget.selected,
      label: 'Familiarity ${widget.value}',
      onTap:
          widget.enabled ? () => widget.onSelected?.call(widget.value) : null,
      child: AnimatedScale(
        duration: AppMotion.micro,
        curve: AppMotion.standard,
        scale: _pressed && widget.enabled ? 0.97 : 1,
        child: Material(
          color: widget.enabled ? background : AppColors.disabledGrey,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.small),
            side: BorderSide(
              color: widget.enabled
                  ? widget.borderColor ?? Colors.transparent
                  : AppColors.disabledGrey,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.small),
            onHighlightChanged: widget.enabled
                ? (value) => setState(() => _pressed = value)
                : null,
            onTap: widget.enabled
                ? () {
                    unawaited(
                      AppHaptics.selection(enabled: widget.hapticsEnabled),
                    );
                    widget.onSelected?.call(widget.value);
                  }
                : null,
            child: SizedBox(
              height: AppSpacing.touchTarget,
              child: Center(
                child: Text(
                  widget.value.toString(),
                  style: AppTextStyles.familiarity.copyWith(
                    color:
                        widget.enabled ? foreground : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
