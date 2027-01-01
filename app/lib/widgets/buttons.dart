import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/widgets/pressable.dart';

/// The most important button of a view.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.glyph,
    this.tooltip,
    this.showsLabel = true,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final Glyph? glyph;
  final String? tooltip;

  /// Without it, there is only the [glyph] to see.
  final bool showsLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Pressable(
      label: label,
      tooltip: tooltip,
      onPressed: onPressed,
      builder: (context, {required isHovered}) => AnimatedContainer(
        duration: motionOf(context),
        constraints: BoxConstraints(minHeight: boxHeight(context, 38)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
        decoration: ShapeDecoration(
          color: isHovered ? tokens.accentHover : tokens.accent,
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            if (glyph case final glyph?)
              GlyphView(glyph, color: tokens.onAccent),
            if (showsLabel)
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: tokens.strong.copyWith(color: tokens.onAccent),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A round button that only shows a symbol.
class GlyphButton extends StatelessWidget {
  const GlyphButton(
    this.glyph, {
    required this.label,
    required this.onPressed,
    this.size = 32,
    this.isOn,
    this.colorOn,
    super.key,
  });

  final Glyph glyph;

  /// For screen readers and as a tooltip.
  final String label;
  final VoidCallback onPressed;
  final double size;

  /// Null if it cannot be switched on and off.
  final bool? isOn;

  /// Color of the symbol while it is on.
  final Color? colorOn;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Pressable(
      label: label,
      tooltip: label,
      isOn: isOn,
      onPressed: onPressed,
      builder: (context, {required isHovered}) => AnimatedContainer(
        duration: motionOf(context),
        width: size * symbolScaleOf(context),
        height: size * symbolScaleOf(context),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isHovered
              ? tokens.iconHover
              : tokens.iconHover.withValues(alpha: 0),
        ),
        child: GlyphView(
          glyph,
          isFilled: isOn ?? false,
          color: isOn ?? false
              ? colorOn ?? tokens.text
              : isHovered
              ? tokens.text
              : tokens.dim,
        ),
      ),
    );
  }
}
