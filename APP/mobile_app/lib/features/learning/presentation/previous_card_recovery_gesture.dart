import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:french_vocab_mobile/core/design/design.dart';

class PreviousCardRecoveryGestureArea extends StatefulWidget {
  const PreviousCardRecoveryGestureArea({
    required this.child,
    required this.previousPreview,
    required this.onRecover,
    this.enabled = true,
    this.hapticsEnabled = true,
    this.threshold = 72,
    super.key,
  });

  final Widget child;
  final Widget? previousPreview;
  final VoidCallback onRecover;
  final bool enabled;
  final bool hapticsEnabled;
  final double threshold;

  @override
  State<PreviousCardRecoveryGestureArea> createState() {
    return _PreviousCardRecoveryGestureAreaState();
  }
}

class _PreviousCardRecoveryGestureAreaState
    extends State<PreviousCardRecoveryGestureArea> {
  double _dragOffset = 0;
  bool _armed = false;

  bool get _canRecover => widget.enabled && widget.previousPreview != null;

  @override
  Widget build(BuildContext context) {
    final progress = (_dragOffset / widget.threshold).clamp(0.0, 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: _canRecover
          ? (_) {
              setState(() {
                _armed = true;
                _dragOffset = 0;
              });
              if (widget.hapticsEnabled) {
                HapticFeedback.selectionClick();
              }
            }
          : null,
      onLongPressMoveUpdate: _canRecover
          ? (details) {
              if (!_armed) {
                return;
              }
              setState(() {
                _dragOffset = details.offsetFromOrigin.dy
                    .clamp(0.0, widget.threshold * 1.25)
                    .toDouble();
              });
            }
          : null,
      onLongPressEnd: _canRecover
          ? (_) {
              final shouldRecover = _armed && _dragOffset >= widget.threshold;
              _resetDrag();
              if (shouldRecover) {
                widget.onRecover();
              }
            }
          : null,
      onLongPressCancel: _canRecover ? _resetDrag : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.large),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (widget.previousPreview != null && progress > 0)
              IgnorePointer(
                child: AnimatedOpacity(
                  duration: AppMotion.micro,
                  curve: AppMotion.standard,
                  opacity: progress * 0.68,
                  child: Transform.translate(
                    offset: Offset(0, -28 + (progress * 28)),
                    child: Transform.scale(
                      scale: 0.97 + (progress * 0.03),
                      child: widget.previousPreview,
                    ),
                  ),
                ),
              ),
            AnimatedSlide(
              duration: _armed ? Duration.zero : AppMotion.cardTransition,
              curve: AppMotion.standard,
              offset: Offset(0, _dragOffset / 360),
              child: widget.child,
            ),
          ],
        ),
      ),
    );
  }

  void _resetDrag() {
    if (!_armed && _dragOffset == 0) {
      return;
    }
    setState(() {
      _armed = false;
      _dragOffset = 0;
    });
  }
}
