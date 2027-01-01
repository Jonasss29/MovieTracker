import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// All values that make up a design. Widgets take them from here and never
/// define their own (docs/design/DESIGN.md §5 and §6).
///
/// Holds only what a widget already uses and grows with the screens.
@immutable
class DesignTokens extends ThemeExtension<DesignTokens> {
  const DesignTokens({
    required this.fontFamily,
    required this.skyTop,
    required this.text,
    required this.dim,
    required this.placeholder,
    required this.accent,
    required this.onAccent,
    required this.error,
    required this.raised,
    required this.fieldRadius,
    required this.rowHeight,
  });

  /// "Blaue Stunde", the default design.
  static const blueHour = DesignTokens(
    fontFamily: 'Figtree',
    // Repeated in both runners as the window color before the first frame.
    skyTop: Color(0xFF0C1526),
    text: Color(0xFFEDF1F8),
    dim: Color(0xFFB6C3DA),
    placeholder: Color(0xFFB3BED0),
    accent: Color(0xFFF0C6A2),
    onAccent: Color(0xFF33200F),
    error: Color(0xFFFFB9AE),
    raised: Color(0x16FFFFFF),
    fieldRadius: 11,
    rowHeight: 42,
  );

  final String fontFamily;
  final Color skyTop;
  final Color text;
  final Color dim;

  /// Hints in empty fields.
  final Color placeholder;

  /// Only for the most important button, the focus and actions in hints.
  final Color accent;
  final Color onAccent;
  final Color error;

  /// All other buttons and fields.
  final Color raised;
  final double fieldRadius;

  /// Row of the list in a window that is not narrow.
  final double rowHeight;

  /// Normal text, titles in the list and buttons.
  TextStyle get body => _type(14.5, line: 20);

  /// The most important button.
  TextStyle get strong => _type(14.5, line: 20, weight: FontWeight.w600);

  /// Notes and names of fields.
  TextStyle get small => _type(13, line: 18);

  /// The design shows its font at 101 %. Every [line] has a whole and even
  /// height, because Flutter paints text on whole pixels.
  TextStyle _type(
    double size, {
    required double line,
    FontWeight weight = FontWeight.w400,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: size * 1.01,
    height: line / (size * 1.01),
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: weight,
  );

  static DesignTokens of(BuildContext context) =>
      Theme.of(context).extension<DesignTokens>()!;

  /// Hands the values to the widgets of Flutter, too.
  ThemeData toTheme() {
    OutlineInputBorder border([BorderSide side = BorderSide.none]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(fieldRadius),
          borderSide: side,
        );
    return ThemeData(
      fontFamily: fontFamily,
      colorScheme: ColorScheme.dark(
        surface: skyTop,
        onSurface: text,
        primary: accent,
        onPrimary: onAccent,
        secondaryContainer: raised,
        onSecondaryContainer: text,
        error: error,
      ),
      textTheme: TextTheme(
        bodyLarge: body,
        bodyMedium: body,
        bodySmall: small,
        labelLarge: body,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: raised,
        hintStyle: TextStyle(color: placeholder),
        border: border(),
        focusedBorder: border(BorderSide(color: accent)),
        focusedErrorBorder: border(BorderSide(color: accent)),
      ),
      extensions: [this],
    );
  }

  @override
  DesignTokens copyWith({
    String? fontFamily,
    Color? skyTop,
    Color? text,
    Color? dim,
    Color? placeholder,
    Color? accent,
    Color? onAccent,
    Color? error,
    Color? raised,
    double? fieldRadius,
    double? rowHeight,
  }) => DesignTokens(
    fontFamily: fontFamily ?? this.fontFamily,
    skyTop: skyTop ?? this.skyTop,
    text: text ?? this.text,
    dim: dim ?? this.dim,
    placeholder: placeholder ?? this.placeholder,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    error: error ?? this.error,
    raised: raised ?? this.raised,
    fieldRadius: fieldRadius ?? this.fieldRadius,
    rowHeight: rowHeight ?? this.rowHeight,
  );

  @override
  DesignTokens lerp(DesignTokens? other, double t) => other == null
      ? this
      : DesignTokens(
          fontFamily: t < 0.5 ? fontFamily : other.fontFamily,
          skyTop: Color.lerp(skyTop, other.skyTop, t)!,
          text: Color.lerp(text, other.text, t)!,
          dim: Color.lerp(dim, other.dim, t)!,
          placeholder: Color.lerp(placeholder, other.placeholder, t)!,
          accent: Color.lerp(accent, other.accent, t)!,
          onAccent: Color.lerp(onAccent, other.onAccent, t)!,
          error: Color.lerp(error, other.error, t)!,
          raised: Color.lerp(raised, other.raised, t)!,
          fieldRadius: lerpDouble(fieldRadius, other.fieldRadius, t)!,
          rowHeight: lerpDouble(rowHeight, other.rowHeight, t)!,
        );
}
