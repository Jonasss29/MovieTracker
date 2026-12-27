import 'dart:io';
import 'dart:ui' as ui;

import 'package:design_probe/design.dart';
import 'package:design_probe/main.dart';
import 'package:design_probe/model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Draws the app without a window, at the same sizes as the pictures of the HTML draft.
/// Run with --dart-define=OUT=<folder>. The title bar of the draft (31 px) counts as sky above the app.
const out = String.fromEnvironment('OUT');

typedef Shot = ({String name, double width, bool violet, double scale, void Function(AppState)? set, Future<void> Function(WidgetTester)? act});

Shot shot(String name, double width, {bool violet = false, double scale = 1, void Function(AppState)? set, Future<void> Function(WidgetTester)? act}) => (name: name, width: width, violet: violet, scale: scale, set: set, act: act);

final shots = [
  for (final (v, p) in const [(false, ''), (true, 'v-')]) ...[
    shot('${p}wide', 1498, violet: v),
    shot('${p}mid', 818, violet: v),
    shot('${p}narrow', 398, violet: v),
  ],
  shot('long', 1498, set: (a) => a.useData('long')),
  shot('longnarrow', 398, set: (a) => a.useData('long')),
  shot('many', 1498, set: (a) => a..useData('many')..showTab('all')),
  shot('empty', 1498, set: (a) => a.useData('empty')),
  shot('all', 1498, set: (a) => a.showTab('all')),
  shot('narrowall', 398, set: (a) => a.showTab('all')),
  shot('watchlist', 1498, set: (a) => a.showTab('watchlist')),
  shot('watched', 1498, set: (a) => a.showTab('watched')),
  shot('awaiting', 1498, set: (a) => a.showTab('awaiting')),
  shot('midopen', 818, set: (a) => a.select('i2', andOpen: true)),
  shot('narrowopen', 398, set: (a) => a.select('i1', andOpen: true)),
  shot('armed', 1498, set: (a) => a.askOrDelete(a.selected!)),
  shot('toast', 1498, set: (a) => a.nextEpisode(a.selected!)),
  shot('scripts', 1498, set: (a) => a.useData('scripts')),
  for (final s in const [1.25, 1.5, 2.0]) ...[
    shot('scale-${(s * 100).round()}-wide', 1498, scale: s),
    shot('scale-${(s * 100).round()}-mid', 818, scale: s),
    shot('scale-${(s * 100).round()}-narrow', 398, scale: s),
  ],
  shot('scale-200-toast', 1498, scale: 2, set: (a) => a.nextEpisode(a.selected!)),
  shot('scale-200-open', 818, scale: 2, set: (a) => a.select('i1', andOpen: true)),
  shot('menu', 1498, act: (t) => t.tap(find.text('Alle Tags'))),
  shot('focus', 1498, act: (t) async {
    for (var n = 0; n < 7; n++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
    }
  }),
];

void main() {
  late String json;
  setUpAll(() async {
    await (FontLoader('Figtree')..addFont(rootBundle.load('assets/fonts/Figtree.ttf'))).load();
    await Sky.load();
    json = await rootBundle.loadString('assets/data.json');
  });

  for (final s in shots) {
    testWidgets(s.name, (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Size(s.width, 724);
      addTearDown(tester.view.reset);
      final app = AppState.parse(json), key = GlobalKey();
      s.set?.call(app);
      debugDisableShadows = false; // tests draw shadows as solid boxes otherwise
      await tester.pumpWidget(RepaintBoundary(key: key, child: ProbeApp(app: app, look: ValueNotifier(s.violet ? Design.violetteStunde : Design.blaueStunde), grain: ValueNotifier(false), textScale: s.scale, above: 31)));
      await s.act?.call(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      if (out.isNotEmpty) {
        await tester.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$out/${s.name}.png').writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      await tester.pumpWidget(const SizedBox());
      debugDisableShadows = true;
      app.dispose();
    });
  }
}
