import 'package:flutter/material.dart';

/// All values that make up a design. Widgets take them from here and never
/// define their own (docs/design/DESIGN.md §5 and §6).
///
/// Holds only what a widget already uses and grows with the screens.
@immutable
class DesignTokens extends ThemeExtension<DesignTokens> {
  const DesignTokens({
    required this.skyTop,
    required this.text,
    required this.accent,
    required this.onAccent,
    required this.raised,
  });

  /// "Blaue Stunde", the default design.
  static const blueHour = DesignTokens(
    // Repeated in both runners as the window color before the first frame.
    skyTop: Color(0xFF0C1526),
    text: Color(0xFFEDF1F8),
    accent: Color(0xFFF0C6A2),
    onAccent: Color(0xFF33200F),
    raised: Color(0x16FFFFFF),
  );

  final Color skyTop;
  final Color text;

  /// Only for the most important button, the focus and actions in hints.
  final Color accent;
  final Color onAccent;

  /// All other buttons and fields.
  final Color raised;

  static DesignTokens of(BuildContext context) =>
      Theme.of(context).extension<DesignTokens>()!;

  /// Hands the colors to the widgets of Flutter, too.
  ThemeData toTheme() => ThemeData(
    colorScheme: ColorScheme.dark(
      surface: skyTop,
      onSurface: text,
      primary: accent,
      onPrimary: onAccent,
      secondaryContainer: raised,
      onSecondaryContainer: text,
    ),
    extensions: [this],
  );

  @override
  DesignTokens copyWith({
    Color? skyTop,
    Color? text,
    Color? accent,
    Color? onAccent,
    Color? raised,
  }) => DesignTokens(
    skyTop: skyTop ?? this.skyTop,
    text: text ?? this.text,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    raised: raised ?? this.raised,
  );

  @override
  DesignTokens lerp(DesignTokens? other, double t) => other == null
      ? this
      : DesignTokens(
          skyTop: Color.lerp(skyTop, other.skyTop, t)!,
          text: Color.lerp(text, other.text, t)!,
          accent: Color.lerp(accent, other.accent, t)!,
          onAccent: Color.lerp(onAccent, other.onAccent, t)!,
          raised: Color.lerp(raised, other.raised, t)!,
        );
}
