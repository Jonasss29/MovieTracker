import 'package:flutter/widgets.dart';
import 'package:movietracker/design/scaling.dart';

/// The symbols of the app, drawn on a grid of 24 x 24. The symbols of Flutter
/// are not packed.
///
/// The shapes are path data as in SVG files, limited to what [_parse] knows.
/// `R x y width height radius` adds a rectangle.
enum Glyph {
  movie([
    'R 3 5 18 14 2',
    'M7.5 5v14M16.5 5v14M3 12h4.5M16.5 12H21', //
  ]),
  series(['R 3 7 18 12 2', 'm8.5 3 3.5 4 3.5-4']),
  plus(['M12 5v14M5 12h14']),
  down(['m6 9.5 6 6 6-6']),
  check(['m5 12.5 4.5 4.5L19 7.5']);

  const Glyph(this._shapes);

  final List<String> _shapes;

  static final _paths = <Glyph, Path>{};

  Path get path => _paths[this] ??= _shapes.fold(
    Path(),
    (path, shape) => path..addPath(_parse(shape), Offset.zero),
  );
}

/// Shows a symbol. Says nothing to screen readers, so what it stands for has to
/// be a label of the widget around it.
class GlyphView extends StatelessWidget {
  const GlyphView(this.glyph, {required this.color, this.size = 18, super.key});

  final Glyph glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size * symbolScaleOf(context)),
    painter: _GlyphPainter(glyph, color),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);

  final Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      glyph.path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}

final _token = RegExp(r'[A-Za-z]|-?(?:\d*\.\d+|\d+)');

/// Reads lines only. Small letters are relative to the current point.
Path _parse(String shape) {
  final tokens = [for (final match in _token.allMatches(shape)) match[0]!];
  final path = Path();
  var index = 0;
  var command = '';
  var pen = Offset.zero;
  double next() => double.parse(tokens[index++]);
  while (index < tokens.length) {
    if (RegExp('[A-Za-z]').hasMatch(tokens[index])) command = tokens[index++];
    final from = command == command.toLowerCase() ? pen : Offset.zero;
    switch (command) {
      case 'R':
        final box = Rect.fromLTWH(next(), next(), next(), next());
        path.addRRect(RRect.fromRectAndRadius(box, Radius.circular(next())));
      case 'M' || 'm':
        pen = from + Offset(next(), next());
        path.moveTo(pen.dx, pen.dy);
        // More numbers without a letter are lines.
        command = command == 'm' ? 'l' : 'L';
      case 'L' || 'l':
        pen = from + Offset(next(), next());
        path.lineTo(pen.dx, pen.dy);
      case 'H' || 'h':
        pen = Offset(from.dx + next(), pen.dy);
        path.lineTo(pen.dx, pen.dy);
      case 'V' || 'v':
        pen = Offset(pen.dx, from.dy + next());
        path.lineTo(pen.dx, pen.dy);
      default:
        throw ArgumentError('Unknown command');
    }
  }
  return path;
}
