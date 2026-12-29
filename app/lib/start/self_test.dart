import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:movietracker/app.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// What a start with `--self-test` found out (SPEC.md §12.1). Only the exit
/// code leaves the app.
enum SelfTestResult {
  passed(0),
  unexpectedError(1),
  invalidPath(10),
  notWritable(11),
  inUse(12),

  /// Refused, so that a test never touches real data.
  holdsData(13);

  const SelfTestResult(this.exitCode);

  final int exitCode;
}

/// Starts the app as usual and completes as soon as its window shows something
/// or anything goes wrong. Never completes if no window appears, so the caller
/// has to set a time limit.
Future<SelfTestResult> runSelfTest(
  String dataDir, {
  DataFolder Function(String path) open = DataFolder.open,
}) async {
  try {
    if (DataFolder.holdsData(dataDir)) return SelfTestResult.holdsData;
  } on FileSystemException {
    return SelfTestResult.unexpectedError;
  }

  final result = Completer<SelfTestResult>();
  void finish(SelfTestResult value) {
    if (!result.isCompleted) result.complete(value);
  }

  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (_) => finish(SelfTestResult.unexpectedError);
  binding.platformDispatcher.onError = (_, _) {
    finish(SelfTestResult.unexpectedError);
    return true;
  };
  unawaited(
    _windowIsVisible(binding).then((_) => finish(SelfTestResult.passed)),
  );
  runApp(
    MovieTrackerApp(
      openDataFolder: () {
        try {
          return open(dataDir);
        } on DataFolderException catch (error) {
          finish(switch (error.problem) {
            DataFolderProblem.invalidPath => SelfTestResult.invalidPath,
            DataFolderProblem.notWritable => SelfTestResult.notWritable,
            DataFolderProblem.inUse => SelfTestResult.inUse,
          });
          rethrow;
        }
      },
      quit: () {},
    ),
  );
  return result.future;
}

Future<void> _windowIsVisible(WidgetsBinding binding) async {
  await binding.waitUntilFirstFrameRasterized;
  // The engine on Windows calls a window visible before it is shown. There
  // tools/bin/package.dart looks for the window from outside.
  if (Platform.isWindows) return;
  const visible = {AppLifecycleState.resumed, AppLifecycleState.inactive};
  while (!visible.contains(binding.lifecycleState)) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}
