import 'package:flutter/widgets.dart';

/// The hand-drawn icons of the draft on a 24 x 24 grid.
/// 'R x y width height radius' and 'O x y radius' stand for rectangle and circle, everything else is SVG path data.
const _shapes = <String, List<String>>{
  'movie': ['R 3 5 18 14 2', 'M7.5 5v14M16.5 5v14M3 12h4.5M16.5 12H21'],
  'series': ['R 3 7 18 12 2', 'm8.5 3 3.5 4 3.5-4'],
  'search': ['O 11 11 6.5', 'm16 16 4.5 4.5'],
  'copy': ['R 9 9 11 11 2', 'M15 9V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v7a2 2 0 0 0 2 2h3'],
  'plus': ['M12 5v14M5 12h14'],
  'close': ['m6 6 12 12M18 6 6 18'],
  'paste': ['M9 5H6.5A1.5 1.5 0 0 0 5 6.5v12A1.5 1.5 0 0 0 6.5 20h11a1.5 1.5 0 0 0 1.5-1.5v-12A1.5 1.5 0 0 0 17.5 5H15', 'R 9 3 6 4 1', 'M12 10.5v6M9.5 14l2.5 2.5 2.5-2.5'],
  'play': ['M8 5.5v13l10-6.5z'],
  'check': ['m5 12.5 4.5 4.5L19 7.5'],
  'again': ['M5 12a7 7 0 1 0 2.2-5.1M5 4.5V8h3.5'],
  'back': ['M14.5 5.5 8 12l6.5 6.5'],
  'down': ['m6 9.5 6 6 6-6'],
  'star': ['m12 3.8 2.5 5.2 5.7.8-4.1 4 1 5.7-5.1-2.7-5.1 2.7 1-5.7-4.1-4 5.7-.8z'],
  'trash': ['M5 7h14M10 7V4.5h4V7M7 7l.8 12.5h8.4L17 7'],
  'open': ['M14 4h6v6M20 4l-9 9M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5'],
  'more': ['O 12 5.5 1.2', 'O 12 12 1.2', 'O 12 18.5 1.2'],
  'split': ['R 3.5 5 17 14 2', 'M14 5v14'],
};
final _paths = <String, Path>{};

/// Icons grow with the text, but only up to one and a half: larger ones take the room away from the titles.
double iconScale(BuildContext context) => (MediaQuery.textScalerOf(context).scale(14.5) / 14.5).clamp(1, 1.5);

class Glyph extends StatelessWidget {
  const Glyph(this.name, {super.key, this.size = 18, required this.color, this.fill = false});
  final String name;
  final double size;
  final Color color;
  final bool fill;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size * iconScale(context)), painter: _GlyphPainter(name, color, fill));
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.name, this.color, this.fill);
  final String name;
  final Color color;
  final bool fill;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _paths[name] ??= _shapes[name]!.fold(Path(), (p, s) => p..addPath(_parse(s), Offset.zero));
    canvas.scale(size.width / 24);
    if (fill) canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.name != name || old.color != color || old.fill != fill;
}

final _token = RegExp(r'[A-Za-z]|-?(?:\d*\.\d+|\d+)');

/// Just enough SVG for the shapes above: M, L, H, V, A and Z, absolute and relative.
Path _parse(String source) {
  final t = [for (final m in _token.allMatches(source)) m[0]!];
  final path = Path();
  var at = 0, command = '', pen = Offset.zero, start = Offset.zero;
  double next() => double.parse(t[at++]);
  while (at < t.length) {
    if (RegExp('[A-Za-z]').hasMatch(t[at])) command = t[at++];
    final from = command == command.toLowerCase() ? pen : Offset.zero;
    switch (command) {
      case 'R':
        path.addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(next(), next(), next(), next()), Radius.circular(next())));
      case 'O':
        path.addOval(Rect.fromCircle(center: Offset(next(), next()), radius: next()));
      case 'M' || 'm':
        pen = start = from + Offset(next(), next());
        path.moveTo(pen.dx, pen.dy);
        command = command == 'm' ? 'l' : 'L'; // further pairs are lines
      case 'L' || 'l':
        pen = from + Offset(next(), next());
        path.lineTo(pen.dx, pen.dy);
      case 'H' || 'h':
        pen = Offset(from.dx + next(), pen.dy);
        path.lineTo(pen.dx, pen.dy);
      case 'V' || 'v':
        pen = Offset(pen.dx, from.dy + next());
        path.lineTo(pen.dx, pen.dy);
      case 'A' || 'a':
        final radius = Radius.elliptical(next(), next()), rotation = next(), large = next() == 1, clockwise = next() == 1;
        pen = from + Offset(next(), next());
        path.arcToPoint(pen, radius: radius, rotation: rotation, largeArc: large, clockwise: clockwise);
      case 'Z' || 'z':
        path.close();
        pen = start;
      default:
        throw FormatException('Unknown command $command', source);
    }
  }
  return path;
}
