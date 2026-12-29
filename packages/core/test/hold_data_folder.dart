import 'dart:async';
import 'dart:io';

import 'package:movietracker_core/movietracker_core.dart';

/// Holds the data folder given as argument until the process is killed. Stands
/// in for a second app in `data_folder_test.dart`.
Future<void> main(List<String> args) async {
  DataFolder.open(args.single);
  stdout.writeln('locked');
  await Completer<void>().future.timeout(const Duration(minutes: 1));
}
