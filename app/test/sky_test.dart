import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/sky.dart';

const _designs = {
  'blue hour': DesignTokens.blueHour,
  'violet hour': DesignTokens.violetHour,
};

void main() {
  const width = 192;
  const height = 108;

  for (final MapEntry(key: name, value: tokens) in _designs.entries) {
    group(name, () {
      late final pixels = skyPixels(tokens, width, height);

      Color at(int x, int y) {
        final start = (y * width + x) * 4;
        final [red, green, blue, alpha] = pixels.sublist(start, start + 4);
        return Color.fromARGB(alpha, red, green, blue);
      }

      test('begins with the color of the title bar', () {
        // The gradient is a little tilted, so it only starts at the left.
        expect(at(0, 0), _isCloseTo(tokens.skyTop, 2));
      });

      test('glows in the lower right corner', () {
        final glow = at((0.82 * width).round(), height - 1);
        final other = at(0, height - 1);
        expect(glow.r, greaterThan(other.r + 0.1));
        expect(at(width ~/ 2, height ~/ 2), _isCloseTo(tokens.skyMiddle, 4));
      });

      test('has noise instead of stripes', () {
        // Without noise, the upper half would have whole rows of one color.
        for (var y = 0; y < height; y++) {
          expect({
            for (var x = 0; x < width; x++) at(x, y),
          }, hasLength(isNot(1)));
        }
      });

      /// The brightest spot in the upper [part] of the window.
      Color brightest([double part = 1]) => [
        for (var y = 0; y < height * part; y++)
          for (var x = 0; x < width; x++) at(x, y),
      ].reduce((a, b) => a.computeLuminance() > b.computeLuminance() ? a : b);

      test('leaves every text readable', () {
        Color on(Color below, Color above) => Color.alphaBlend(above, below);
        final sky = brightest();
        final top = brightest(0.2);
        final hovered = on(sky, tokens.rowHover);
        final selected = on(sky, tokens.selected);
        // Further down, less important text next to the list does not reach
        // this contrast yet (PLAN.md §8).
        final sheet = on(brightest(0.9), tokens.sheet);
        final box = on(sheet, tokens.surface);
        final pairs = <String, (Color, Color)>{
          for (final MapEntry(key: place, value: background) in {
            'sky': sky,
            'popup': tokens.popup,
            'window': on(sky, tokens.glass),
            'toast': on(sky, tokens.toast),
            'ground': tokens.ground,
          }.entries)
            for (final MapEntry(key: text, value: color) in {
              'text': tokens.text,
              'dim': tokens.dim,
              'error': tokens.error,
              'accent': tokens.accent,
            }.entries)
              '$text on $place': (color, background),
          'text on selected row': (tokens.text, selected),
          // Errors and actions in this row would only reach 4.0 (PLAN.md §8).
          'dim on selected row': (tokens.selectedDim, selected),
          for (final MapEntry(key: text, value: color) in {
            'text': tokens.text,
            'dim': tokens.selectedDim,
            'error': tokens.error,
            'accent': tokens.accent,
          }.entries)
            '$text on row below the pointer': (color, hovered),
          // The entry next to the list, above it and instead of it.
          for (final MapEntry(key: place, value: background) in {
            'sheet': sheet,
            'box in the sheet': box,
            'button in the sheet': on(box, tokens.raised),
            'box above the list': on(
              tokens.glass.withValues(alpha: 1),
              tokens.raised,
            ),
            'box in a narrow window': on(tokens.ground, tokens.surface),
          }.entries)
            for (final MapEntry(key: text, value: color) in {
              'text': tokens.text,
              'dim': tokens.selectedDim,
            }.entries)
              '$text on $place': (color, background),
          // Errors are below a field, not in it.
          for (final MapEntry(key: place, value: (background, field)) in {
            'the sheet': (sheet, on(sheet, tokens.sheetField)),
            'the box in the sheet': (box, on(box, tokens.sheetField)),
            'the box above the list': (
              on(tokens.glass.withValues(alpha: 1), tokens.raised),
              on(
                on(tokens.glass.withValues(alpha: 1), tokens.raised),
                tokens.sheetField,
              ),
            ),
          }.entries) ...{
            'placeholder in $place': (tokens.placeholder, field),
            'text in a field in $place': (tokens.text, field),
            'error in $place': (tokens.error, background),
          },
          for (final MapEntry(key: text, value: color) in {
            'text': tokens.text,
            'dim': tokens.selectedDim,
            'symbol': tokens.news,
          }.entries)
            '$text on news in the sheet': (color, on(sheet, tokens.selected)),
          'placeholder': (tokens.placeholder, on(top, tokens.raised)),
          'switch': (tokens.dim, on(top, tokens.raised)),
          'number in the tab': (tokens.tabOnCount, on(top, tokens.tabOn)),
          'button': (tokens.onAccent, tokens.accent),
          'button below the pointer': (tokens.onAccent, tokens.accentHover),
          'news': (tokens.onNews, tokens.news),
          'delete': (tokens.onDanger, tokens.danger),
        };

        expect({
          for (final MapEntry(key: name, value: (text, background))
              in pairs.entries)
            if (_contrast(text, background) < 4.5)
              name: _contrast(text, background),
        }, isEmpty);
      });
    });
  }
}

Matcher _isCloseTo(Color color, int steps) => predicate<Color>(
  (other) => [
    other.r - color.r,
    other.g - color.g,
    other.b - color.b,
  ].every((difference) => difference.abs() <= steps / 255),
  'is at most $steps steps away from $color',
);

/// The formula of the WCAG.
double _contrast(Color a, Color b) {
  final lights = [a.computeLuminance(), b.computeLuminance()];
  return (lights.reduce(math.max) + 0.05) / (lights.reduce(math.min) + 0.05);
}
