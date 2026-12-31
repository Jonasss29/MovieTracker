import 'dart:io';

import 'package:movietracker_core/movietracker_core.dart';

/// Opens the data in the folder given as argument with the password given
/// after it. Started by `encryption_test.dart`, which reads the console.
Future<void> main(List<String> args) async {
  final folder = DataFolder.open(args.first);
  try {
    await MediaLibrary.open(
      folder,
      appVersion: '0.1.0',
      secret: Password(args.last),
    );
  } on StorageException catch (error) {
    stdout.writeln('problem: ${error.problem.name}');
  }
  folder.close();
}
