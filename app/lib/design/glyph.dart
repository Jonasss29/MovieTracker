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
  minus(['M5 12h14']),
  close(['m6 6 12 12M18 6 6 18']),
  down(['m6 9.5 6 6 6-6']),
  check(['m5 12.5 4.5 4.5L19 7.5']),
  star([
    'm12 3.8 2.5 5.2 5.7.8-4.1 4 1 5.7-5.1-2.7-5.1 2.7 1-5.7-4.1-4 5.7-.8z',
  ]),
  paste([
    'M9 5H6.5L5 6.5v12L6.5 20h11l1.5-1.5v-12L17.5 5H15',
    'R 9 3 6 4 1',
    'M12 10.5v6M9.5 14l2.5 2.5 2.5-2.5', //
  ]),
  copy(['R 9 9 11 11 2', 'M15 9V5.5L13.5 4h-8L4 5.5v8L5.5 15H9']),
  back(['M14.5 5.5 8 12l6.5 6.5']),
  split(['R 3.5 5 17 14 2', 'M14 5v14']),
  open(['M14 4h6v6M20 4l-9 9', 'M18 14v4.5L16.5 20h-11L4 18.5v-11L5.5 6H10']),
  bell(['M6 16.5v-6L7.5 6.5 12 4.5l4.5 2 1.5 4v6l1.5 1h-15z', 'M10 20.5h4']);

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
  const GlyphView(
    this.glyph, {
    required this.color,
    this.size = 18,
    this.isFilled = false,
    super.key,
  });

  final Glyph glyph;
  final Color color;
  final double size;
  final bool isFilled;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size * symbolScaleOf(context)),
    painter: _GlyphPainter(glyph, color, isFilled: isFilled),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color, {required this.isFilled});

  final Glyph glyph;
  final Color color;
  final bool isFilled;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    if (isFilled) canvas.drawPath(glyph.path, Paint()..color = color);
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
      old.glyph != glyph || old.color != color || old.isFilled != isFilled;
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
      case 'Z' || 'z':
        path.close();
      default:
        throw ArgumentError('Unknown command');
    }
  }
  return path;
}
