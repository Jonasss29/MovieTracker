import 'package:flutter/material.dart';

/// All values that make up a design. Widgets take them from here and never
/// define their own (docs/design/DESIGN.md §5 and §6).
///
/// Holds only what a widget already uses and grows with the screens.
@immutable
class DesignTokens extends ThemeExtension<DesignTokens> {
  const DesignTokens({required this.skyTop, required this.text});

  /// "Blaue Stunde", the default design.
  static const blueHour = DesignTokens(
    // Repeated in both runners as the window color before the first frame.
    skyTop: Color(0xFF0C1526),
    text: Color(0xFFEDF1F8),
  );

  final Color skyTop;
  final Color text;

  static DesignTokens of(BuildContext context) =>
      Theme.of(context).extension<DesignTokens>()!;

  ThemeData toTheme() =>
      ThemeData(brightness: Brightness.dark, extensions: [this]);

  @override
  DesignTokens copyWith({Color? skyTop, Color? text}) =>
      DesignTokens(skyTop: skyTop ?? this.skyTop, text: text ?? this.text);

  @override
  DesignTokens lerp(DesignTokens? other, double t) => other == null
      ? this
      : DesignTokens(
          skyTop: Color.lerp(skyTop, other.skyTop, t)!,
          text: Color.lerp(text, other.text, t)!,
        );
}
