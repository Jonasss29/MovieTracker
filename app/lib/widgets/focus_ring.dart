import 'package:flutter/widgets.dart';

/// Shows the keyboard focus. Painted on top, so that it never changes the size
/// of anything.
class FocusRing extends CustomPainter {
  const FocusRing(this.color, this.radius, this.distance);

  final Color color;
  final double radius;

  /// Between the edge and the line. Negative if it has to be inside.
  final double distance;

  @override
  void paint(Canvas canvas, Size size) {
    final box = (Offset.zero & size).inflate(distance);
    final corner = (radius + distance).clamp(0.0, box.shortestSide / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(corner)),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(FocusRing old) =>
      old.color != color || old.radius != radius || old.distance != distance;
}
