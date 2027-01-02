import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/widgets/focus_ring.dart';

/// Everything that can be pressed, with pointer, keyboard or screen reader.
/// What it looks like is up to [builder].
class Pressable extends StatefulWidget {
  const Pressable({
    required this.label,
    required this.onPressed,
    required this.builder,
    this.tooltip,
    this.isSelected,
    this.isOn,
    this.isHeader = false,
    this.radius = _fullyRound,
    this.ringDistance = 3,
    this.shrinks = true,
    this.autofocus = false,
    this.focus,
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

  /// Null if it cannot be switched on and off.
  final bool? isOn;

  /// Whether it also is the heading of what follows.
  final bool isHeader;

  /// Corners of the line around it that shows the keyboard focus.
  final double radius;

  /// Between the edge and that line. Negative if it has to be inside.
  final double ringDistance;

  /// Whether it gets a little smaller while it is pressed.
  final bool shrinks;
  final bool autofocus;

  /// Only needed to give it the focus from outside.
  final FocusNode? focus;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _isHovered = false;
  bool _hasFocus = false;

  /// Only if the focus is there because of the keyboard.
  bool _showsFocus = false;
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
      header: widget.isHeader ? true : null,
      label: widget.label,
      selected: widget.isSelected,
      toggled: widget.isOn,
      inMutuallyExclusiveGroup: widget.isSelected != null,
      focusable: true,
      focused: _hasFocus,
      onTap: widget.onPressed,
      child: FocusableActionDetector(
        focusNode: widget.focus,
        autofocus: widget.autofocus,
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (value) => setState(() => _isHovered = value),
        onFocusChange: (value) => setState(() => _hasFocus = value),
        onShowFocusHighlight: (value) => setState(() => _showsFocus = value),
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
              foregroundPainter: _showsFocus
                  ? FocusRing(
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
