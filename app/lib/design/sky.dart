import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:movietracker/design/design_tokens.dart';

/// The background behind the whole window (docs/design/DESIGN.md §4).
///
/// Shows a finished picture and only stretches it, because painting the
/// gradients for every frame is too slow while the window changes its size.
/// Without an [image] there is only the color of the title bar.
class Sky extends StatelessWidget {
  const Sky({required this.image, required this.child, super.key});

  final ui.Image? image;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ColoredBox(color: DesignTokens.of(context).skyTop),
      if (image != null) RawImage(image: image, fit: BoxFit.fill),
      // A layer of its own, so that neither repaints because of the other.
      RepaintBoundary(child: child),
    ],
  );
}

/// Paints the sky of [tokens] once, in an isolate of its own.
Future<ui.Image> createSky(DesignTokens tokens) async {
  const width = 1920;
  const height = 1080;
  final pixels = await Isolate.run(() => skyPixels(tokens, width, height));
  final image = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    width,
    height,
    ui.PixelFormat.rgba8888,
    image.complete,
  );
  return image.future;
}

/// The colors of the sky, four bytes for each pixel from the top left.
///
/// A noise of one step in brightness is part of the picture. Without it, the
/// gradients would show stripes.
@visibleForTesting
Uint8List skyPixels(DesignTokens tokens, int width, int height) {
  final top = _Rgb(tokens.skyTop);
  final middle = _Rgb(tokens.skyMiddle);
  final bottom = _Rgb(tokens.skyBottom);
  final lights = [
    _Light(
      _Rgb(tokens.skyHorizon),
      x: 0.70 * width,
      y: 1.12 * height,
      radiusX: 1.20 * width * 0.76,
      radiusY: 0.46 * height * 0.76,
    ),
    _Light(
      _Rgb(tokens.skyGlow),
      x: 0.82 * width,
      y: 1.08 * height,
      radiusX: 0.58 * width * 0.74,
      radiusY: 0.34 * height * 0.74,
    ),
  ];

  const angle = 176 * math.pi / 180;
  final directionX = math.sin(angle);
  final directionY = -math.cos(angle);
  final length = width * directionX + height * directionY;

  final pixels = Uint8List(width * height * 4);
  var random = 1;
  double nextRandom() {
    random = (random * 1103515245 + 12345) & 0x7FFFFFFF;
    return random / 0x80000000;
  }

  var index = 0;
  for (var row = 0; row < height; row++) {
    final y = row + 0.5;
    // Most rows have none, which makes the start noticeably faster.
    final visible = [
      for (final light in lights)
        if (light.reaches(y)) light,
    ];
    for (var column = 0; column < width; column++) {
      final x = column + 0.5;
      final position =
          ((x - width / 2) * directionX + (y - height / 2) * directionY) /
              length +
          0.5;
      final isUpper = position < 0.55;
      final from = isUpper ? top : middle;
      final to = isUpper ? middle : bottom;
      final share = isUpper ? position / 0.55 : (position - 0.55) / 0.45;
      var red = from.red + (to.red - from.red) * share;
      var green = from.green + (to.green - from.green) * share;
      var blue = from.blue + (to.blue - from.blue) * share;
      for (final light in visible) {
        final share = light.shareAt(x, y);
        red += (light.color.red - red) * share;
        green += (light.color.green - green) * share;
        blue += (light.color.blue - blue) * share;
      }
      // Two random numbers hide the steps better than one.
      final noise = nextRandom() + nextRandom() - 1;
      pixels[index++] = (red + noise).round().clamp(0, 255);
      pixels[index++] = (green + noise).round().clamp(0, 255);
      pixels[index++] = (blue + noise).round().clamp(0, 255);
      pixels[index++] = 255;
    }
  }
  return pixels;
}

/// An ellipse that is brightest in the middle and ends at its radii.
class _Light {
  const _Light(
    this.color, {
    required this.x,
    required this.y,
    required this.radiusX,
    required this.radiusY,
  });

  final _Rgb color;
  final double x;
  final double y;
  final double radiusX;
  final double radiusY;

  bool reaches(double row) => (row - y).abs() < radiusY;

  /// How much of the color can be seen.
  double shareAt(double column, double row) {
    final distanceX = (column - x) / radiusX;
    final distanceY = (row - y) / radiusY;
    final distance = distanceX * distanceX + distanceY * distanceY;
    return distance >= 1 ? 0 : (1 - math.sqrt(distance)) * color.opacity;
  }
}

/// A color with parts from 0 to 255.
class _Rgb {
  _Rgb(ui.Color color)
    : red = color.r * 255,
      green = color.g * 255,
      blue = color.b * 255,
      opacity = color.a;

  final double red;
  final double green;
  final double blue;
  final double opacity;
}
