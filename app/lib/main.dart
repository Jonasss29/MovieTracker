import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:movietracker/app.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// The runner passes the data folder as the only argument, see `data_dir.cpp`
/// and `data_dir.cc`.
void main(List<String> args) => runApp(
  MovieTrackerApp(
    openDataFolder: () => DataFolder.open(args.single),
    // ServicesBinding.exitApplication crashes on Windows (Flutter 3.47.8).
    quit: () => exit(0),
  ),
);
