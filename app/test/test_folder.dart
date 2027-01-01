import 'dart:io';

/// An empty folder inside of `build`. The app holds its data folder until the
/// process ends, so on Windows only the next run can delete it.
Directory testFolder(String name) {
  final folder = Directory('build/test-data/$name').absolute;
  if (folder.existsSync()) folder.deleteSync(recursive: true);
  return folder..createSync(recursive: true);
}
