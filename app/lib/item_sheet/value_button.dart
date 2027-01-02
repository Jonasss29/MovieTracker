import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/widgets/pressable.dart';

/// A value of an entry. A click turns it into a field (SPEC.md §4.1).
///
/// Its text begins [inset] further right than the button, so that it is in line
/// with everything that cannot be changed.
class ValueButton extends StatelessWidget {
  const ValueButton({
    required this.label,
    required this.onPressed,
    required this.child,
    this.focus,
    this.isHeader = false,
    this.height = 28,
    super.key,
  });

  static const inset = 7.0;

  /// Name and value, for screen readers.
  final String label;
  final VoidCallback onPressed;
  final Widget child;
  final FocusNode? focus;

  /// See [Pressable.isHeader].
  final bool isHeader;

  /// With one line of text in normal size.
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Pressable(
      label: label,
      isHeader: isHeader,
      focus: focus,
      radius: tokens.fieldRadius,
      ringDistance: 0,
      shrinks: false,
      onPressed: onPressed,
      builder: (context, {required isHovered}) => AnimatedContainer(
        duration: motionOf(context),
        constraints: BoxConstraints(minHeight: boxHeight(context, height)),
        padding: const EdgeInsets.symmetric(horizontal: inset, vertical: 4),
        decoration: BoxDecoration(
          color: isHovered ? tokens.raised : tokens.raised.withValues(alpha: 0),
          borderRadius: BorderRadius.circular(tokens.fieldRadius),
        ),
        // In the middle if the button is higher than its text.
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          heightFactor: 1,
          child: child,
        ),
      ),
    );
  }
}
