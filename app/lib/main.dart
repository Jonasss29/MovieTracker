import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:movietracker/app.dart';
import 'package:movietracker/start/open_library.dart';
import 'package:movietracker/start/self_test.dart';

/// The runner passes the data folder as first argument and hands on
/// `--self-test`, see `main.cpp` and `my_application.cc`.
Future<void> main(List<String> args) async {
  final dataDir = args.first;
  if (args.contains('--self-test')) {
    exit((await runSelfTest(dataDir)).exitCode);
  }
  runApp(
    MovieTrackerApp(
      openLibrary: () => openLibrary(dataDir),
      // ServicesBinding.exitApplication crashes on Windows (Flutter 3.47.8).
      quit: () => exit(0),
    ),
  );
}
