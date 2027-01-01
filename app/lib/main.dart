import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:movietracker/app.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/sky.dart';
import 'package:movietracker/desktop/clipboard.dart';
import 'package:movietracker/start/open_library.dart';
import 'package:movietracker/start/self_test.dart';
import 'package:movietracker/window/system_window.dart';

/// The runner passes the data folder as first argument and hands on
/// `--self-test`, see `main.cpp` and `my_application.cc`.
Future<void> main(List<String> args) async {
  final dataDir = args.first;
  ClipboardGuard.install();
  if (SelfTest.of(args) case final test?) {
    exit((await runSelfTest(dataDir, test: test)).exitCode);
  }
  runApp(
    MovieTrackerApp(
      openLibrary: () => openLibrary(dataDir),
      window: SystemWindow(),
      sky: createSky(DesignTokens.blueHour),
      // ServicesBinding.exitApplication crashes on Windows (Flutter 3.47.8).
      quit: () => exit(0),
    ),
  );
}
