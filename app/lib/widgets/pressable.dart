import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/scaling.dart';

/// Everything that can be pressed, with pointer, keyboard or screen reader.
/// What it looks like is up to [builder].
class Pressable extends StatefulWidget {
  const Pressable({
    required this.label,
    required this.onPressed,
    required this.builder,
    this.tooltip,
    this.isSelected,
    this.radius = _fullyRound,
    this.ringDistance = 3,
    this.shrinks = true,
    this.autofocus = false,
    super.key,
  });

  static const _fullyRound = 999.0;

  /// Name for screen readers, which do not read what is inside of [builder].
  final String label;
  final VoidCallback onPressed;
  final Widget Function(BuildContext context, {required bool isHovered})
  builder;
  final String? tooltip;

  /// Null if it is a button and not one of several choices.
  final bool? isSelected;

  /// Corners of the line around it that shows the keyboard focus.
  final double radius;

  /// Between the edge and that line. Negative if it has to be inside.
  final double ringDistance;

  /// Whether it gets a little smaller while it is pressed.
  final bool shrinks;
  final bool autofocus;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _isHovered = false;
  bool _isFocused = false;
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (widget.shrinks) setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      label: widget.label,
      selected: widget.isSelected,
      inMutuallyExclusiveGroup: widget.isSelected != null,
      onTap: widget.onPressed,
      child: FocusableActionDetector(
        autofocus: widget.autofocus,
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (value) => setState(() => _isHovered = value),
        onShowFocusHighlight: (value) => setState(() => _isFocused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onPressed(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          child: AnimatedScale(
            scale: _isPressed ? pressedScale : 1,
            duration: motionOf(context),
            child: CustomPaint(
              foregroundPainter: _isFocused
                  ? _FocusRing(
                      DesignTokens.of(context).accent,
                      widget.radius,
                      widget.ringDistance,
                    )
                  : null,
              child: widget.builder(context, isHovered: _isHovered),
            ),
          ),
        ),
      ),
    );
    return widget.tooltip == null
        ? button
        : Tooltip(
            message: widget.tooltip,
            excludeFromSemantics: true,
            child: button,
          );
  }
}

/// Painted on top, so that the focus never changes the size of anything.
class _FocusRing extends CustomPainter {
  const _FocusRing(this.color, this.radius, this.distance);

  final Color color;
  final double radius;
  final double distance;

  @override
  void paint(Canvas canvas, Size size) {
    final box = (Offset.zero & size).inflate(distance);
    final corner = (radius + distance).clamp(0.0, box.shortestSide / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(corner)),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_FocusRing old) =>
      old.color != color || old.radius != radius || old.distance != distance;
}
