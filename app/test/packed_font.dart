import 'package:flutter/services.dart';
import 'package:movietracker/design/design_tokens.dart';

/// Loads the font of the app. Without it, tests use one whose letters are
/// about twice as wide, and say nothing about what fits.
Future<void> loadPackedFont() => (FontLoader(
  DesignTokens.blueHour.fontFamily,
)..addFont(rootBundle.load('fonts/Figtree.ttf'))).load();
