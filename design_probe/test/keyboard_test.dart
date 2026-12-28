import 'package:design_probe/design.dart';
import 'package:design_probe/main.dart';
import 'package:design_probe/model.dart';
import 'package:design_probe/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Everything of the probe without a mouse.
void main() {
  late String json;
  setUpAll(() async {
    await (FontLoader('Figtree')..addFont(rootBundle.load('assets/fonts/Figtree.ttf'))).load();
    json = await rootBundle.loadString('assets/data.json');
  });

  Future<AppState> start(WidgetTester t, {double width = 1498}) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = Size(width, 756);
    addTearDown(t.view.reset);
    final app = AppState.parse(json);
    await t.pumpWidget(ProbeApp(app: app, look: ValueNotifier(Design.blaueStunde), grain: ValueNotifier(false)));
    await t.pump();
    return app;
  }

  Future<void> press(WidgetTester t, LogicalKeyboardKey k, {LogicalKeyboardKey? hold}) async {
    if (hold != null) await t.sendKeyDownEvent(hold);
    await t.sendKeyEvent(k);
    if (hold != null) await t.sendKeyUpEvent(hold);
    await t.pump();
  }

  String focused() {
    final f = FocusManager.instance.primaryFocus!;
    return f.context!.findAncestorWidgetOfExactType<Tap>()?.label ?? f.debugLabel ?? '?';
  }

  for (final width in const [1498.0, 818.0, 398.0]) {
    testWidgets('tab order at $width', (t) async {
      final app = await start(t, width: width);
      final stops = <String>[], unmarked = <String>[];
      for (var n = 0; n < 80; n++) {
        await press(t, LogicalKeyboardKey.tab);
        final f = FocusManager.instance.primaryFocus!, at = '${focused()} @${f.rect.left.round()},${f.rect.top.round()}';
        if (stops.contains(at)) break;
        stops.add(at);
        if (t.widgetList<FocusRing>(find.byType(FocusRing)).where((r) => r.show).length != 1) unmarked.add(at);
      }
      debugPrint('${width.round()}: ${stops.map((s) => s.split(' @').first).join(' | ')}');
      expect(unmarked, isEmpty, reason: 'every stop shows exactly one ring');
      await t.pumpWidget(const SizedBox());
      app.dispose();
    });
  }

  testWidgets('keys do what the notes promise', (t) async {
    final app = await start(t);
    final first = app.selectedId, count = app.count('all');
    await press(t, LogicalKeyboardKey.arrowDown);
    expect(app.selectedId, isNot(first));
    await press(t, LogicalKeyboardKey.arrowUp);
    expect(app.selectedId, first);

    final episode = app.selected!.episode!;
    await press(t, LogicalKeyboardKey.arrowUp, hold: LogicalKeyboardKey.altLeft);
    expect(app.selected!.episode, episode + 1);
    await press(t, LogicalKeyboardKey.keyZ, hold: LogicalKeyboardKey.controlLeft);
    expect(app.selected!.episode, episode);

    await press(t, LogicalKeyboardKey.delete);
    expect(app.armedId, first, reason: 'asks first');
    await press(t, LogicalKeyboardKey.delete);
    expect(app.count('all'), count, reason: 'a quick second press is no answer');
    await press(t, LogicalKeyboardKey.escape);
    expect(app.armedId, isNull);
    await press(t, LogicalKeyboardKey.delete);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await press(t, LogicalKeyboardKey.delete);
    expect(app.count('all'), count - 1);
    await press(t, LogicalKeyboardKey.keyZ, hold: LogicalKeyboardKey.controlLeft);
    expect(app.count('all'), count);

    await press(t, LogicalKeyboardKey.arrowRight);
    expect(app.tab, 'watchlist');
    await press(t, LogicalKeyboardKey.digit2, hold: LogicalKeyboardKey.controlLeft);
    expect(app.kind, 'movie');
    await t.pumpWidget(const SizedBox());
    app.dispose();
  });

  testWidgets('narrow: the open entry keeps the focus to itself', (t) async {
    final app = await start(t, width: 398);
    app.select('i1', andOpen: true);
    await t.pump();
    final stops = <String>{};
    for (var n = 0; n < 40; n++) {
      await press(t, LogicalKeyboardKey.tab);
      stops.add(focused());
    }
    debugPrint('398, entry open: ${stops.join(' | ')}');
    expect(stops, isNot(contains('Neuer Titel')));
    expect(stops, contains('Zurück'));
    await t.pumpWidget(const SizedBox());
    app.dispose();
  });

  testWidgets('less motion: nothing moves after a change', (t) async {
    for (final less in const [false, true]) {
      t.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: less);
      final app = await start(t, width: 818);
      await t.pumpAndSettle(); // the scroll bar fades in at the start
      app.select('i2', andOpen: true);
      await t.pump();
      await t.pump();
      expect(t.hasRunningAnimations, !less);
      await t.pumpWidget(const SizedBox());
      app.dispose();
    }
    t.platformDispatcher.clearAccessibilityFeaturesTestValue();
  });
}
