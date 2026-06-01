import 'package:flutter/material.dart';

import '../app_motion.dart';

class AppPolishedReveal extends StatelessWidget {
  const AppPolishedReveal({
    required this.visible,
    required this.child,
    this.alignment = Alignment.center,
    this.duration = AppMotion.reveal,
    super.key,
  });

  final bool visible;
  final Widget child;
  final Alignment alignment;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.standard,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final scale = Tween<double>(begin: 0.985, end: 1).animate(
          CurvedAnimation(parent: animation, curve: AppMotion.standard),
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: scale,
            alignment: alignment,
            child: child,
          ),
        );
      },
      child: visible
          ? KeyedSubtree(
              key: const ValueKey<String>('app-polished-reveal-visible'),
              child: child,
            )
          : const SizedBox.shrink(
              key: ValueKey<String>('app-polished-reveal-hidden'),
            ),
    );
  }
}
