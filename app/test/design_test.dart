import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/design/design_tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const tokens = DesignTokens.blueHour;

  Size measure(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    addTearDown(painter.dispose);
    return painter.size;
  }

  test('the font is packed together with its license', () async {
    final fonts = jsonDecode(await rootBundle.loadString('FontManifest.json'));
    final font = (fonts as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .singleWhere((font) => font['family'] == tokens.fontFamily);
    final files = font['fonts'] as List<dynamic>;
    final file = (files.single as Map<String, dynamic>)['asset'] as String;

    expect(
      await rootBundle.loadString('fonts/OFL.txt'),
      contains('SIL OPEN FONT LICENSE Version 1.1'),
    );

    // Tests use a font with equally wide letters unless they load another one.
    final before = measure('Salt Border', tokens.body);
    await (FontLoader(
      tokens.fontFamily,
    )..addFont(rootBundle.load(file))).load();
    final normal = measure('Salt Border', tokens.body);
    expect(normal.width, isNot(before.width));
    // One file has all weights.
    expect(
      measure('Salt Border', tokens.strong).width,
      greaterThan(normal.width),
    );
    expect(normal.height, 20);
    expect(measure('Salt Border', tokens.small).height, 18);
  });
}
