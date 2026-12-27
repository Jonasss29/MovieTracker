import 'package:design_probe/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Prints where Flutter puts the baseline of Figtree, and how wide text gets per weight.
void main() {
  test('metrics', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await (FontLoader('Figtree')..addFont(rootBundle.load('assets/fonts/Figtree.ttf'))).load();
    TextPainter p(TextStyle s, [String t = 'Nordlichtprotokoll', TextHeightBehavior? b]) => TextPainter(text: TextSpan(text: t, style: s), textDirection: TextDirection.ltr, textHeightBehavior: b)..layout();
    final s = type(14.5, Colors.white);
    String line(TextPainter p) => 'height ${p.height.toStringAsFixed(2)} baseline ${p.computeDistanceToActualBaseline(TextBaseline.alphabetic).toStringAsFixed(2)} width ${p.width.toStringAsFixed(2)}';
    debugPrint('even          ${line(p(s))}');
    debugPrint('proportional  ${line(p(s.copyWith(leadingDistribution: TextLeadingDistribution.proportional)))}');
    debugPrint('no height     ${line(p(const TextStyle(fontFamily: 'Figtree', fontSize: 14.645)))}');
    for (final w in const [300, 400, 500, 600, 700]) {
      debugPrint('weight $w: ${line(p(type(27, Colors.white, weight: w)))}');
    }
    for (final t in const ['0000', '1111', '8888']) {
      debugPrint('$t  tnum ${p(type(14.5, Colors.white, figures: true), t).width.toStringAsFixed(2)}  without ${p(s, t).width.toStringAsFixed(2)}');
    }
  });
}
