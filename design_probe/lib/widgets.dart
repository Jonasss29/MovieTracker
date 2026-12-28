import 'package:flutter/material.dart';

import 'design.dart';
import 'icons.dart';

/// How much larger the system wants text. Boxes with text in them grow along, so nothing is cut off.
double textScale(BuildContext context) => MediaQuery.textScalerOf(context).scale(14.5) / 14.5;

/// Height of a box around one line of text: the line grows, the space around it stays.
double grow(BuildContext context, double height) => height + 21 * (textScale(context) - 1);

/// Zero when the system asks for less motion.
Duration motion(BuildContext context, [int ms = 180]) => MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: ms);

/// Everything that can be pressed: hover, keyboard focus, pressed state, tooltip and a name for screen readers.
class Tap extends StatefulWidget {
  const Tap({super.key, required this.onTap, required this.builder, this.label, this.tooltip, this.on, this.radius = 99, this.shrink = true, this.ringInset = -3, this.autofocus = false});
  final VoidCallback onTap;
  final Widget Function(BuildContext context, bool hover) builder;
  final String? label, tooltip;
  final bool? on;
  final double radius, ringInset;
  final bool shrink, autofocus;

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool _hover = false, _focus = false, _down = false;

  @override
  Widget build(BuildContext context) {
    Widget child = FocusRing(show: _focus, radius: widget.radius, inset: widget.ringInset, child: widget.builder(context, _hover));
    if (widget.shrink) child = AnimatedScale(scale: _down ? .96 : 1, duration: motion(context), child: child);
    child = Semantics(
      button: true,
      label: widget.label,
      toggled: widget.on,
      excludeSemantics: widget.label != null,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        autofocus: widget.autofocus,
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _down = true),
          onTapUp: (_) => setState(() => _down = false),
          onTapCancel: () => setState(() => _down = false),
          child: child,
        ),
      ),
    );
    final tip = widget.tooltip;
    return tip == null ? child : Tooltip(message: tip, excludeFromSemantics: true, waitDuration: const Duration(milliseconds: 600), child: child);
  }
}

/// Outline for keyboard focus, drawn outside of the element so its size does not change.
class FocusRing extends StatelessWidget {
  const FocusRing({super.key, required this.show, required this.radius, this.inset = -3, required this.child});
  final bool show;
  final double radius, inset;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(foregroundPainter: show ? _RingPainter(Design.of(context).accent, radius, inset) : null, child: child);
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.color, this.radius, this.inset);
  final Color color;
  final double radius, inset;

  @override
  void paint(Canvas canvas, Size size) {
    final box = (Offset.zero & size).deflate(inset), r = (radius - inset).clamp(0.0, box.shortestSide / 2);
    canvas.drawRRect(
        RRect.fromRectAndRadius(box, Radius.circular(r)),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color || old.radius != radius || old.inset != inset;
}

/// A round button with text, with or without an icon.
class PillButton extends StatelessWidget {
  const PillButton(this.text, {super.key, this.icon, required this.onTap, this.primary = false, this.height = 34, this.pad = 16, this.size = 14.5, this.iconSize = 18, this.wide = false, this.tooltip, this.label});
  final String text;
  final String? icon, tooltip, label;
  final VoidCallback onTap;
  final bool primary, wide;
  final double height, pad, size, iconSize;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context), color = primary ? d.onAccent : d.text;
    return Tap(
      onTap: onTap,
      tooltip: tooltip,
      label: label ?? text,
      builder: (context, hover) => AnimatedContainer(
        duration: motion(context),
        height: grow(context, height),
        padding: EdgeInsets.symmetric(horizontal: pad),
        decoration: BoxDecoration(
          color: primary ? (hover ? d.accentHover : d.accent) : wide ? (hover ? d.wideButtonHover : d.wideButton) : (hover ? d.raisedHover : d.raised),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, spacing: 6, children: [
          if (icon != null) Glyph(icon!, size: iconSize, color: color),
          if (text.isNotEmpty) Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: type(size, color, weight: primary ? 600 : 400))),
        ]),
      ),
    );
  }
}

/// A round button that only shows an icon. [label] names it for screen readers and in the tooltip.
class IconTap extends StatelessWidget {
  const IconTap(this.icon, {super.key, required this.label, this.tooltip, required this.onTap, this.color, this.on, this.fill = false, this.width = 32, this.height = 32, this.background});
  final String icon, label;
  final String? tooltip;
  final VoidCallback onTap;
  final Color? color, background;
  final bool? on;
  final bool fill;
  final double width, height;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    return Tap(
      onTap: onTap,
      label: label,
      tooltip: tooltip ?? label,
      on: on,
      builder: (context, hover) => AnimatedContainer(
        duration: motion(context),
        width: width * iconScale(context),
        height: height * iconScale(context),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: hover ? d.iconHover : background ?? d.iconHover.withValues(alpha: 0), borderRadius: BorderRadius.circular(99)),
        child: Glyph(icon, color: hover && color == null ? d.text : color ?? d.dim, fill: fill),
      ),
    );
  }
}

/// A value that can be changed on the spot: dashed line below the text. Editing itself is not part of the probe.
class Dashed extends StatelessWidget {
  const Dashed(this.text, {super.key, required this.style, this.line = true, this.visible = true, required this.onTap, required this.tooltip});
  final String text, tooltip;
  final TextStyle style;
  final bool line, visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    return Tap(
      onTap: onTap,
      tooltip: tooltip,
      label: '$text, ändern',
      radius: 4,
      shrink: false,
      builder: (context, hover) => CustomPaint(
        painter: visible && line ? _DashPainter(d.dashes) : null,
        child: Text(text, maxLines: 1, softWrap: false, style: visible ? style : style.copyWith(color: const Color(0x00000000))),
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color, y = size.height + 1;
    for (var x = -5.0; x < size.width + 5; x += 5) {
      canvas.drawRect(Rect.fromLTWH(x, y, (size.width + 5 - x).clamp(0, 3), 1), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/* ---------- selection list ---------- */

/// Replaces the select box of the browser, which does not exist here.
class Drop extends StatelessWidget {
  const Drop({super.key, required this.name, required this.value, required this.options, required this.onPick, this.width, this.height = 34, this.quiet = false, this.arrow = true, this.color});
  final String name, value;
  final List<(String, String)> options;
  final ValueChanged<String> onPick;
  final double? width;
  final double height;
  final bool quiet, arrow;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context), text = options.firstWhere((o) => o.$1 == value).$2;
    return Tap(
      onTap: () => _open(context),
      label: '$name: $text',
      radius: quiet ? 8 : d.radius,
      shrink: false,
      builder: (context, hover) => Container(
        width: width,
        height: grow(context, height),
        padding: quiet ? const EdgeInsets.only(left: 4, right: 6) : const EdgeInsets.only(left: 14, right: 8),
        decoration: BoxDecoration(color: hover && !quiet ? d.raisedHover : hover ? d.wideButton : quiet ? null : d.raised, borderRadius: BorderRadius.circular(quiet ? 8 : d.radius)),
        child: Row(children: [
          Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: type(14.5, color ?? d.text))),
          if (arrow) Glyph('down', size: 14, color: d.dim),
        ]),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final picked = await showChoices(context, options, value);
    if (picked != null) onPick(picked);
  }
}

Future<String?> showChoices(BuildContext context, List<(String, String)> options, String? value) {
  final box = context.findRenderObject()! as RenderBox, nav = Navigator.of(context);
  final at = box.localToGlobal(Offset.zero, ancestor: nav.context.findRenderObject()) & box.size;
  return nav.push(_ChoiceRoute(at, options, value));
}

class _ChoiceRoute extends PopupRoute<String> {
  _ChoiceRoute(this.at, this.options, this.value);
  final Rect at;
  final List<(String, String)> options;
  final String? value;

  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => true;
  @override
  String get barrierLabel => 'Schließen';
  @override
  Duration get transitionDuration => const Duration(milliseconds: 140);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) => CustomSingleChildLayout(delegate: _ChoicePlace(at), child: _Choices(options: options, value: value, minWidth: at.width));

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      MediaQuery.disableAnimationsOf(context) ? child : FadeTransition(opacity: animation, child: child);
}

class _ChoicePlace extends SingleChildLayoutDelegate {
  _ChoicePlace(this.at);
  final Rect at;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => BoxConstraints(maxWidth: c.maxWidth - 16, maxHeight: c.maxHeight - 16);
  @override
  Offset getPositionForChild(Size size, Size child) {
    final below = at.bottom + 4, top = below + child.height <= size.height - 8 ? below : (at.top - 4 - child.height).clamp(8.0, size.height - 8 - child.height);
    return Offset(at.left.clamp(8.0, size.width - 8 - child.width), top);
  }

  @override
  bool shouldRelayout(_ChoicePlace old) => old.at != at;
}

class _Choices extends StatelessWidget {
  const _Choices({required this.options, required this.value, required this.minWidth});
  final List<(String, String)> options;
  final String? value;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: d.popup, borderRadius: BorderRadius.circular(13), border: Border.all(color: d.popupLine), boxShadow: const [BoxShadow(color: Color(0xBB000000), blurRadius: 40, offset: Offset(0, 14))]),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: SingleChildScrollView(
          child: IntrinsicWidth(
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: minWidth - 14),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (v, text) in options)
                  Tap(
                    onTap: () => Navigator.of(context).pop(v),
                    autofocus: v == value,
                    radius: 8,
                    shrink: false,
                    ringInset: 1,
                    on: v == value,
                    builder: (context, hover) => Container(
                      height: grow(context, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(color: hover ? d.segmentOn : v == value ? d.raised : null, borderRadius: BorderRadius.circular(8)),
                      child: Row(spacing: 16, children: [
                        Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: type(14.5, d.text, weight: v == value ? 600 : 400))),
                        if (v == value) Glyph('check', size: 16, color: d.dim),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A key as a small frame.
class KeyCap extends StatelessWidget {
  const KeyCap(this.text, {super.key, this.line});
  final String text;
  final Color? line;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(border: Border.all(color: line ?? d.line), borderRadius: BorderRadius.circular(4)),
      child: Text(text, style: type(12, d.dim)),
    );
  }
}

class NewPill extends StatelessWidget {
  const NewPill(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final d = Design.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(color: d.news, borderRadius: BorderRadius.circular(99)),
      child: Text(text, style: type(12, d.onNews, weight: 600)),
    );
  }
}
