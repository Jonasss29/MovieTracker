import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/widgets/pressable.dart';

/// Of a button with small text.
const _smallPadding = 10.0;
const _smallGlyph = 15.0;

/// The most important button of a view.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.glyph,
    this.tooltip,
    this.showsLabel = true,
    this.isSmall = false,
    this.height = 38,
    this.focus,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final Glyph? glyph;
  final String? tooltip;

  /// Without it, there is only the [glyph] to see.
  final bool showsLabel;

  /// See [SecondaryButton.isSmall].
  final bool isSmall;
  final double height;
  final FocusNode? focus;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Pressable(
      label: label,
      tooltip: tooltip,
      focus: focus,
      onPressed: onPressed,
      builder: (context, {required isHovered}) => AnimatedContainer(
        duration: motionOf(context),
        constraints: BoxConstraints(minHeight: boxHeight(context, height)),
        padding: EdgeInsets.symmetric(
          horizontal: isSmall ? _smallPadding : 20,
          vertical: isSmall ? 6 : 9,
        ),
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
              GlyphView(
                glyph,
                color: tokens.onAccent,
                size: isSmall ? _smallGlyph : 18,
              ),
            if (showsLabel)
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: (isSmall ? tokens.small : tokens.strong).copyWith(
                    color: tokens.onAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Any other button with a text.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    required this.label,
    required this.onPressed,
    this.glyph,
    this.tooltip,
    this.keys,
    this.isQuiet = false,
    this.isSmall = false,
    this.height = 34,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final Glyph? glyph;
  final String? tooltip;

  /// Shown next to the [label].
  final String? keys;

  /// Only has a background while the pointer is above it.
  final bool isQuiet;

  /// For several buttons next to each other in the entry.
  final bool isSmall;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Pressable(
      label: label,
      tooltip: tooltip,
      onPressed: onPressed,
      builder: (context, {required isHovered}) => AnimatedContainer(
        duration: motionOf(context),
        constraints: BoxConstraints(minHeight: boxHeight(context, height)),
        padding: EdgeInsets.symmetric(
          horizontal: isSmall
              ? _smallPadding
              : isQuiet
              ? 9
              : 16,
          vertical: isSmall ? 6 : 7,
        ),
        decoration: ShapeDecoration(
          color: isHovered
              ? tokens.raisedHover
              : isQuiet
              ? tokens.raised.withValues(alpha: 0)
              : tokens.raised,
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: isSmall ? 6 : 8,
          children: [
            if (glyph case final glyph?)
              GlyphView(
                glyph,
                color: tokens.text,
                size: isSmall ? _smallGlyph : 18,
              ),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: (isSmall ? tokens.small : tokens.body).copyWith(
                  color: isQuiet && !isHovered ? tokens.dim : tokens.text,
                ),
              ),
            ),
            if (keys case final keys?) KeyHint(keys),
          ],
        ),
      ),
    );
  }
}

/// A piece of text that can be pressed.
class TextAction extends StatelessWidget {
  const TextAction({
    required this.label,
    required this.onPressed,
    required this.style,
    this.keys,
    this.height = 28,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final TextStyle style;

  /// Shown next to the [label].
  final String? keys;
  final double height;

  @override
  Widget build(BuildContext context) => Pressable(
    label: label,
    radius: DesignTokens.of(context).fieldRadius,
    ringDistance: 2,
    shrinks: false,
    onPressed: onPressed,
    builder: (context, {required isHovered}) => ConstrainedBox(
      constraints: BoxConstraints(minHeight: boxHeight(context, height)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Flexible(
            child: Text(
              label,
              style: style.copyWith(
                decoration: isHovered ? TextDecoration.underline : null,
                decorationColor: style.color,
              ),
            ),
          ),
          if (keys case final keys?) KeyHint(keys),
        ],
      ),
    ),
  );
}

/// Names the keys that do the same as a button.
class KeyHint extends StatelessWidget {
  const KeyHint(this.keys, {super.key});

  final String keys;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        border: Border.all(color: tokens.miniLine),
        borderRadius: BorderRadius.circular(tokens.keyRadius),
      ),
      child: Text(keys, style: tokens.tiny.copyWith(color: tokens.dim)),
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
    this.fillsGlyph = true,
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

  /// Whether the symbol is filled while it is on. Otherwise the area around it
  /// is.
  final bool fillsGlyph;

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
              : (isOn ?? false) && !fillsGlyph
              ? tokens.selected
              : tokens.iconHover.withValues(alpha: 0),
        ),
        child: GlyphView(
          glyph,
          isFilled: (isOn ?? false) && fillsGlyph,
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
