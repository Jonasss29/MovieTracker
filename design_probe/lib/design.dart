import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// One look of the app. A second look is a second set of values, no widget knows which one is active.
@immutable
class Design extends ThemeExtension<Design> {
  const Design({
    required this.name,
    required this.text,
    required this.dim,
    required this.selectedDim,
    required this.placeholder,
    required this.ground,
    required this.glass,
    required this.popup,
    required this.header,
    required this.selected,
    required this.accent,
    required this.onAccent,
    required this.accentHover,
    required this.news,
    required this.onNews,
    required this.favourite,
    required this.dashes,
    required this.scrollThumb,
    required this.tabOn,
    required this.tabOnCount,
    required this.selectedMiniLine,
    required this.toast,
    required this.sky,
  });

  final String name;

  // Colours that differ between the looks.
  final Color text, dim, selectedDim, placeholder;
  final Color ground, glass, popup, header, selected;
  final Color accent, onAccent, accentHover, news, onNews, favourite;
  final Color dashes, scrollThumb, tabOn, tabOnCount, selectedMiniLine, toast;
  final SkyColors sky;

  // Colours both looks share so far. They stay tokens, so a later look can change them.
  Color get surface => const Color(0x0CFFFFFF);
  Color get raised => const Color(0x16FFFFFF);
  Color get raisedHover => const Color(0x29FFFFFF);
  Color get iconHover => const Color(0x21FFFFFF);
  Color get rowHover => const Color(0x0BFFFFFF);
  Color get line => const Color(0x17FFFFFF);
  Color get miniLine => const Color(0x3DFFFFFF);
  Color get popupLine => const Color(0x24FFFFFF);
  Color get toastLine => const Color(0x2EFFFFFF);
  Color get segmentOn => const Color(0x26FFFFFF);
  Color get sheet => const Color(0x0DFFFFFF);
  Color get wideButton => const Color(0x1AFFFFFF);
  Color get wideButtonHover => const Color(0x2EFFFFFF);
  Color get danger => const Color(0xFF8A2A38);
  Color get onDanger => const Color(0xFFFFFFFF);

  // Shapes.
  double get radius => 11;
  double get rowRadius => 12;
  double get cardRadius => 14;
  double get sheetRadius => 16;
  double get toastRadius => 18;
  double get rowHeight => 42;
  double get narrowRowHeight => 54;

  static Design of(BuildContext context) => Theme.of(context).extension<Design>()!;

  @override
  Design copyWith() => this;

  /// Looks are switched, not blended.
  @override
  Design lerp(Design? other, double t) => t < .5 || other == null ? this : other;

  static const blaueStunde = Design(
    name: 'Blaue Stunde',
    text: Color(0xFFEDF1F8),
    dim: Color(0xFFB6C3DA),
    selectedDim: Color(0xFFB6C3DA),
    placeholder: Color(0xFFB3BED0),
    ground: Color(0xFF14203A),
    glass: Color(0xF71A2742),
    popup: Color(0xFF28395C),
    header: Color(0xF514213A),
    selected: Color(0x26A9C4F0),
    accent: Color(0xFFF0C6A2),
    onAccent: Color(0xFF33200F),
    accentHover: Color(0xFFFFDCC0),
    news: Color(0xFFB7D2FF),
    onNews: Color(0xFF0D2145),
    favourite: Color(0xFFEFD38F),
    dashes: Color(0xFF415A83),
    scrollThumb: Color(0xFF354A6B),
    tabOn: Color(0x1CFFFFFF),
    tabOnCount: Color(0xFFB6C3DA),
    selectedMiniLine: Color(0x3DFFFFFF),
    toast: Color(0xF7283A5E),
    sky: SkyColors(
      top: Color(0xFF0C1526),
      middle: Color(0xFF12203A),
      bottom: Color(0xFF1A2C4E),
      horizon: Color(0x9933507F),
      glow: Color(0x80A0644A),
    ),
  );

  static const violetteStunde = Design(
    name: 'Violette Stunde',
    text: Color(0xFFF1EFF7),
    dim: Color(0xFFC1B8D8),
    selectedDim: Color(0xFFCFC6E4),
    placeholder: Color(0xFFC1B8D8),
    ground: Color(0xFF1C1735),
    glass: Color(0xF7231D40),
    popup: Color(0xFF382F5C),
    header: Color(0xF51D1836),
    selected: Color(0x33A48BF5),
    accent: Color(0xFFCBB9FF),
    onAccent: Color(0xFF231645),
    accentHover: Color(0xFFDFD3FF),
    news: Color(0xFFA9E5D6),
    onNews: Color(0xFF0B332A),
    favourite: Color(0xFFECCA86),
    dashes: Color(0xFF55487B),
    scrollThumb: Color(0xFF463B65),
    tabOn: Color(0x3DA48BF5),
    tabOnCount: Color(0xFFD9CCFF),
    selectedMiniLine: Color(0x99A48BF5),
    toast: Color(0xF7382F5C),
    sky: SkyColors(
      top: Color(0xFF110E20),
      middle: Color(0xFF1A1631),
      bottom: Color(0xFF282049),
      horizon: Color(0x9954408C),
      glow: Color(0x80A4587F),
    ),
  );
}

@immutable
class SkyColors {
  const SkyColors({required this.top, required this.middle, required this.bottom, required this.horizon, required this.glow});
  final Color top, middle, bottom, horizon, glow;
}

/// Ways to paint the sky, kept side by side to compare speed and looks.
enum SkyMethod { shader, gradients, linearOnly, image }

/// The background: a base gradient, a brighter horizon and a warm glow at the lower right.
///
/// [above] is the height that belongs to the sky but lies outside, for example a title bar drawn by the system.
class Sky extends StatelessWidget {
  const Sky({super.key, this.above = 0, this.grain = true, required this.child});
  final double above;
  final bool grain;
  final Widget child;

  static SkyMethod method = SkyMethod.image;
  static ui.FragmentShader? _shader;
  static final _images = <(SkyColors, bool), ui.Image>{};
  static Future<void> load() async => _shader = (await ui.FragmentProgram.fromAsset('shaders/sky.frag')).fragmentShader();

  // The app lies in a layer of its own, so neither repaints because of the other.
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _SkyPainter(Design.of(context).sky, above, grain, _shader == null ? SkyMethod.gradients : method),
        child: RepaintBoundary(child: child),
      );
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.c, this.above, this.grain, this.method);
  final SkyColors c;
  final double above;
  final bool grain;
  final SkyMethod method;

  @override
  void paint(Canvas canvas, Size size) {
    switch (method) {
      case SkyMethod.shader:
        _onePass(canvas, size, above);
      case SkyMethod.image:
        final image = Sky._images[(c, grain)] ??= _render();
        canvas.drawImageRect(image, Offset.zero & Size(image.width + 0, image.height + 0), Rect.fromLTWH(0, -above, size.width, size.height + above), Paint()..filterQuality = FilterQuality.low);
      case SkyMethod.gradients || SkyMethod.linearOnly:
        canvas.save();
        canvas.clipRect(Offset.zero & size);
        canvas.translate(0, -above);
        _gradients(canvas, Size(size.width, size.height + above), method == SkyMethod.linearOnly);
        canvas.restore();
    }
  }

  void _onePass(Canvas canvas, Size size, double above) {
    final s = Sky._shader!;
    var n = 0;
    void set(double v) => s.setFloat(n++, v);
    [size.width, size.height, above, grain ? 1.0 : 0.0].forEach(set);
    for (final k in [c.top, c.middle, c.bottom, c.horizon, c.glow]) {
      [k.r, k.g, k.b, k.a].forEach(set);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = s);
  }

  /// Drawn once and only stretched from then on. The noise has to be in the picture: added later, it could not hide the steps.
  ui.Image _render() {
    const s = Size(1920, 1080);
    final r = ui.PictureRecorder();
    _onePass(Canvas(r), s, 0);
    return r.endRecording().toImageSync(s.width.toInt(), s.height.toInt());
  }

  /// The same gradients as in the style sheet of the draft.
  void _gradients(Canvas canvas, Size s, bool linearOnly) {
    final all = Offset.zero & s;
    // linear-gradient(176deg, top, middle 55%, bottom)
    const angle = 176 * math.pi / 180;
    final dir = Offset(math.sin(angle), -math.cos(angle));
    final half = (s.width * dir.dx.abs() + s.height * dir.dy.abs()) / 2;
    canvas.drawRect(all, Paint()..shader = ui.Gradient.linear(all.center - dir * half, all.center + dir * half, [c.top, c.middle, c.bottom], [0, .55, 1]));
    if (linearOnly) return;
    _ellipse(canvas, all, Offset(.70 * s.width, 1.12 * s.height), 1.20 * s.width, .46 * s.height, c.horizon, .76);
    _ellipse(canvas, all, Offset(.82 * s.width, 1.08 * s.height), .58 * s.width, .34 * s.height, c.glow, .74);
  }

  /// radial-gradient(rx ry at centre, colour, transparent stop). Fades to the same colour without opacity, or the edge turns grey.
  void _ellipse(Canvas canvas, Rect all, Offset centre, double rx, double ry, Color colour, double stop) {
    final m = Matrix4.identity()
      ..translateByDouble(centre.dx, centre.dy, 0, 1)
      ..scaleByDouble(rx, ry, 1, 1);
    canvas.drawRect(all, Paint()..shader = ui.Gradient.radial(Offset.zero, 1, [colour, colour.withValues(alpha: 0)], [0, stop], TileMode.clamp, m.storage));
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.c != c || old.above != above || old.grain != grain || old.method != method;
}

/// Text style in Figtree. The draft shows Figtree at 101 %.
///
/// [line] is the height of a line in pixels. Flutter paints text on a whole pixel within its line but reports the exact
/// position, so odd line heights push text down by up to one pixel. Whole, even heights in boxes of even height avoid that.
TextStyle type(double size, Color colour, {int weight = 400, double? line, bool figures = false, double spacing = 0}) => TextStyle(
      fontFamily: 'Figtree',
      fontSize: size * 1.01,
      height: (line ?? (size <= 13 ? 18 : 20)) / (size * 1.01),
      leadingDistribution: TextLeadingDistribution.even,
      fontWeight: FontWeight(weight),
      color: colour,
      letterSpacing: spacing,
      decoration: TextDecoration.none,
      fontFeatures: figures ? const [FontFeature.tabularFigures()] : null,
    );
