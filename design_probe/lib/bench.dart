import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'model.dart';
import 'window.dart';

/// Scripted runs with frame times. Writes one JSON file and ends the app.
Future<void> runBench(AppState app, ScrollController scroll, String out, String label, String? only) async {
  final times = <FrameTiming>[];
  SchedulerBinding.instance.addTimingsCallback(times.addAll);
  Future<void> pause(int ms) => Future<void>.delayed(Duration(milliseconds: ms));
  final results = <String, Object>{};

  Future<void> run(String name, Future<void> Function() act) async {
    if (only != null && !name.startsWith(only)) return;
    await pause(1200); // timings arrive in batches about once a second
    times.clear();
    final watch = Stopwatch()..start();
    await act();
    final ms = watch.elapsedMilliseconds;
    await pause(1200);
    results[name] = {'ms': ms, ..._summary(times)};
  }

  app
    ..useData('many')
    ..showTab('all');
  await pause(1500);

  await run('scroll, steady', () => scroll.animateTo(12000, duration: const Duration(seconds: 6), curve: Curves.linear));
  await run('scroll, whole list and back', () async {
    await scroll.animateTo(scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 1500), curve: Curves.easeInOut);
    await scroll.animateTo(0, duration: const Duration(milliseconds: 1500), curve: Curves.easeInOut);
  });
  await run('arrow keys, 120 rows', () async {
    for (var n = 0; n < 120; n++) {
      app.move(1);
      await SchedulerBinding.instance.endOfFrame;
    }
  });
  await run('switch tabs, 40 times', () async {
    for (var n = 0; n < 40; n++) {
      app.showTab(const ['watched', 'watchlist', 'all', 'paused'][n % 4]);
      await pause(50);
    }
  });
  if (only == null || only.startsWith('model')) {
    int us(void Function() f) => (Stopwatch()..start()..also(() { for (var n = 0; n < 50; n++) { f(); } })).elapsedMicroseconds ~/ 50;
    results['model, microseconds'] = {
      'visible': us(() => app.visible), 'tab counts': us(() { for (final t in app.tabs) { app.count(t); } }), 'soon': us(() => app.soon), 'tags': us(() => app.allTags),
    };
  }
  app.showTab('all');
  await run('resize window, 1498 to 400 and back', () async {
    for (var n = 0; n <= 240; n++) {
      final t = n <= 120 ? n / 120 : 2 - n / 120;
      await SystemWindow.setClientSize(Size(1498 - 1098 * t, 756));
      await SchedulerBinding.instance.endOfFrame;
    }
  });

  final view = PlatformDispatcher.instance.views.first;
  await File(out).writeAsString(const JsonEncoder.withIndent('  ').convert({'label': label, 'os': Platform.operatingSystem, 'pixelRatio': view.devicePixelRatio, 'refreshRate': view.display.refreshRate, 'runs': results}));
  exit(0);
}

extension on Stopwatch {
  void also(void Function() f) => f();
}

Map<String, Object> _summary(List<FrameTiming> all) {
  double at(List<double> sorted, double q) => sorted.isEmpty ? 0 : sorted[((sorted.length - 1) * q).round()];
  Map<String, Object> of(Duration Function(FrameTiming) f) {
    final ms = [for (final t in all) f(t).inMicroseconds / 1000]..sort();
    return {'p50': at(ms, .5), 'p90': at(ms, .9), 'p99': at(ms, .99), 'max': at(ms, 1)};
  }

  const budget = 1000 / 60;
  // A frame is late when one of the two threads needs longer than the screen gives it. They work side by side.
  final late = all.where((t) => t.buildDuration.inMicroseconds / 1000 > budget || t.rasterDuration.inMicroseconds / 1000 > budget).length;
  return {'frames': all.length, 'late': late, 'inTimePercent': all.isEmpty ? 0 : 100 * (all.length - late) / all.length, 'build': of((t) => t.buildDuration), 'raster': of((t) => t.rasterDuration)};
}
