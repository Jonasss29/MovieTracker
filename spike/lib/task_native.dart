import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter/services.dart';

import 'report.dart';

const _native = MethodChannel('spike/native');

/// Invented link; the outer script looks for these markers in the history.
String clipText(String task) => 'https://example.org/spike-$task';

Future<void> runCopyTask(String task, Report report) async {
  final secret = task == 'copy-secret';
  final sequence = await _native.invokeMethod<int>(secret ? 'copySecret' : 'copy', clipText(task));
  report.check('text was copied', (sequence ?? 0) != 0);
  final back = await Clipboard.getData(Clipboard.kTextPlain);
  report.check('text can be pasted', back?.text == clipText(task));
  if (Platform.isLinux) {
    // Give a second instance time to read it from outside.
    await Future<void>.delayed(const Duration(seconds: 8));
  } else {
    await Future<void>.delayed(const Duration(seconds: 2));
  }
  report.check(
    'own clipboard content can be cleared',
    await _native.invokeMethod<bool>('clearIfUnchanged', sequence) ?? false,
  );
  // Never log the content itself: it could be the user's own clipboard.
  Future<String> state() async => switch ((await Clipboard.getData(Clipboard.kTextPlain))?.text) {
    null => 'no text',
    '' => 'empty text',
    final text when text == clipText(task) => 'still our text',
    _ => 'someone else\'s text',
  };
  final now = await state();
  await Future<void>.delayed(const Duration(seconds: 2));
  final later = await state();
  report.check(
    'our text is gone after clearing',
    now != 'still our text' && later != 'still our text',
    'right away: $now, 2 s later: $later',
  );
}

Future<void> runClipReadTask(Report report) async {
  final targets = await _native.invokeListMethod<String>('clipboardTargets');
  report.info('formats seen by another process', targets);
  report.check('hint is visible', targets?.contains('x-kde-passwordManagerHint') ?? false);
  final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
  report.check('text is readable', text == clipText('copy-secret'));
}

Future<void> runCaptureTask(String task, Report report) async {
  final ok = await _native.invokeMethod<bool>('captureProtection', task == 'capture-on');
  report.check('display affinity set', ok ?? false);
}

Future<void> runWindowTask(String task, Directory dir, Report report) async {
  final file = File('${dir.path}/window.json');
  if (task == 'window-save') {
    const wanted = {'left': 240, 'top': 160, 'right': 1140, 'bottom': 760, 'maximized': 0};
    await _native.invokeMethod<bool>('setPlacement', wanted);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    file.writeAsStringSync(jsonEncode(wanted));
    report.info('position now', await _native.invokeMethod<Object>('getPlacement'));
    return;
  }
  final saved = (jsonDecode(file.readAsStringSync()) as Map).cast<String, Object>();
  report.info('position before restore', await _native.invokeMethod<Object>('getPlacement'));
  await _native.invokeMethod<bool>('setPlacement', saved);
  await Future<void>.delayed(const Duration(milliseconds: 500));
  final now = await _native.invokeMethod<Object>('getPlacement');
  report.info('position after restore', now);
  if (now is Map) {
    report.check('position restored', saved.keys.every((k) => now[k] == saved[k]));
  }
}

Future<void> runCrashTask(String task, Report report) async {
  report.info('crashing with', task);
  if (task == 'crash-dart') {
    Pointer<Int32>.fromAddress(8).value = 1;
  } else {
    await _native.invokeMethod<void>('crash', task.substring('crash-'.length));
  }
  report.check('process should be gone', false);
}
