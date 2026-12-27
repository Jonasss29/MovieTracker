import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'bench.dart';
import 'design.dart';
import 'home.dart';
import 'model.dart';
import 'window.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final options = {for (final a in args) if (a.startsWith('--')) a.substring(2).split('=').first: a.contains('=') ? a.substring(a.indexOf('=') + 1) : 'true'};
  await SystemWindow.listen();
  await SkyPainter.loadGrain();
  final app = await AppState.load();
  final look = ValueNotifier(options['design'] == 'violett' ? Design.violetteStunde : Design.blaueStunde);
  final grain = ValueNotifier(options['grain'] == 'true');
  if (options['data'] case final v?) app.useData(v);
  if (options['tab'] case final v?) app.showTab(v);
  final scroll = ScrollController();
  runApp(ProbeApp(app: app, look: look, grain: grain, scroll: scroll, controls: options['controls'] != 'false', textScale: double.tryParse(options['scale'] ?? '')));
  if (options['size'] case final v?) {
    final [w, h] = v.split('x').map(double.parse).toList();
    await SystemWindow.setClientSize(Size(w, h));
  }
  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  await _painted(); // the size may have changed since
  await SystemWindow.ready();
  if (options['bench'] case final out?) await runBench(app, scroll, out, options['label'] ?? '');
}

/// Completes when the next frame has not only been built but painted.
Future<void> _painted() {
  final done = Completer<void>();
  void check(List<FrameTiming> _) {
    if (!done.isCompleted) done.complete();
  }

  SchedulerBinding.instance
    ..addTimingsCallback(check)
    ..scheduleFrame();
  // In release mode timings arrive only once a second, so the wait has an end of its own.
  return done.future.timeout(const Duration(milliseconds: 100), onTimeout: () {}).whenComplete(() => SchedulerBinding.instance.removeTimingsCallback(check));
}

class ProbeApp extends StatelessWidget {
  const ProbeApp({super.key, required this.app, required this.look, required this.grain, this.scroll, this.controls = false, this.textScale, this.above = 0});
  final AppState app;
  final ValueNotifier<Design> look;
  final ValueNotifier<bool> grain;
  final ScrollController? scroll;
  final bool controls;
  final double? textScale;
  final double above;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([look, grain, SystemWindow.lessMotion]),
        builder: (context, _) {
          final d = look.value;
          SystemWindow.setTitleBar(d.sky.top, d.dim);
          return MaterialApp(
            title: 'MovieTracker',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              brightness: Brightness.dark,
              fontFamily: 'Figtree',
              extensions: [d],
              tooltipTheme: TooltipThemeData(
                decoration: BoxDecoration(color: d.popup, borderRadius: BorderRadius.circular(8), border: Border.all(color: d.popupLine)),
                textStyle: type(12, d.text),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              ),
            ),
            builder: (context, child) {
              final q = MediaQuery.of(context);
              return MediaQuery(
                data: q.copyWith(disableAnimations: q.disableAnimations || SystemWindow.lessMotion.value, textScaler: textScale == null ? null : TextScaler.linear(textScale!)),
                child: child!,
              );
            },
            home: Material(
              type: MaterialType.transparency,
              child: Sky(
                above: above,
                grain: grain.value,
                child: controls ? Column(children: [Expanded(child: HomeView(app: app, scroll: scroll)), _Controls(app: app, look: look, grain: grain)]) : HomeView(app: app, scroll: scroll),
              ),
            ),
          );
        },
      );
}

/// Switches of the probe itself. Deliberately light, so nobody takes them for a part of the app.
class _Controls extends StatelessWidget {
  const _Controls({required this.app, required this.look, required this.grain});
  final AppState app;
  final ValueNotifier<Design> look;
  final ValueNotifier<bool> grain;

  @override
  Widget build(BuildContext context) {
    Widget button(String text, VoidCallback act, {bool on = false}) => GestureDetector(
          onTap: act,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(color: on ? const Color(0xFF1C1E21) : const Color(0xFFCFD2D7), borderRadius: BorderRadius.circular(5)),
            child: Text(text, style: type(12, on ? const Color(0xFFFFFFFF) : const Color(0xFF1C1E21))),
          ),
        );
    return Container(
      width: double.infinity,
      color: const Color(0xFFE3E5E8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Wrap(spacing: 6, runSpacing: 5, children: [
        for (final d in const [Design.blaueStunde, Design.violetteStunde]) button(d.name, () => look.value = d, on: look.value == d),
        const SizedBox(width: 8),
        for (final (id, name) in const [('normal', 'normal'), ('long', 'lange Titel'), ('many', '630 Einträge'), ('empty', 'leer'), ('scripts', 'andere Schriften')]) button(name, () => app.useData(id)),
        const SizedBox(width: 8),
        button('Rauschen im Verlauf', () => grain.value = !grain.value, on: grain.value),
        for (final (w, name) in const [(1498, 'breit'), (818, 'mittel'), (398, 'schmal')]) button(name, () => SystemWindow.setClientSize(Size(w.toDouble(), 756))),
      ]),
    );
  }
}
