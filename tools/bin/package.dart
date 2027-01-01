/// Builds the app and packs it for the system it runs on:
/// `dart run tools/bin/package.dart`.
///
/// The archive lands in `dist/`, but only if it contains no local paths and
/// the app starts from it. That needs a display and opens a few windows.
///
/// With `--clipboard`, it also checks that copying is protected, as it always
/// does in the CI. That overwrites the clipboard and only puts text back. Linux
/// needs `xclip` for it.
library;

import 'dart:io';

import 'package:movietracker_tools/archive.dart';
import 'package:movietracker_tools/package_content.dart';
import 'package:movietracker_tools/project.dart';
import 'package:movietracker_tools/start_checks.dart';

Future<void> main(List<String> options) async {
  if (packedApp.existsSync()) packedApp.deleteSync();

  // Flutter leaves files of earlier builds in its output.
  final bundle = emptyFolder(
    Platform.isWindows
        ? 'app/build/windows/x64/runner/Release/'
        : 'app/build/linux/x64/release/bundle/',
  );
  // `flutter test` leaves a list with local paths there, which would be packed.
  emptyFolder('app/build/native_assets/');
  final build = await Process.start(
    flutter,
    ['build', platform, '--release'],
    workingDirectory: root.resolve('app').toFilePath(),
    mode: ProcessStartMode.inheritStdio,
    runInShell: Platform.isWindows,
  );
  if (await build.exitCode != 0) exit(1);

  final work = emptyFolder('app/build/package/');
  final app = Directory.fromUri(
    work.uri.resolve('content/MovieTracker/app-$platform/'),
  )..createSync(recursive: true);
  _copy(bundle, app);
  final sodium = File.fromUri(app.uri.resolve('libsodium.dll'));
  if (sodium.existsSync()) {
    final cleaned = withoutDebugPath(sodium.readAsBytesSync());
    if (cleaned != null) sodium.writeAsBytesSync(cleaned);
  }
  // Inside of the app folder, so that an update replaces it as well.
  File.fromUri(root.resolve('LICENSE.md'))
      .copySync(app.uri.resolve('LICENSE.txt').toFilePath());

  final problems = checkContent(
    app,
    known: [root.toFilePath(), flutterRoot.path],
  );
  if (problems.isNotEmpty) {
    stdout.writeln('FAILED content\n${problems.join('\n')}');
    exit(1);
  }
  stdout.writeln('ok     content');

  final archiveName = packedApp.uri.pathSegments.last;
  final archive = File.fromUri(work.uri.resolve(archiveName));
  pack(app.parent.parent, 'MovieTracker', archive);
  final unpacked = Directory.fromUri(work.uri.resolve('$difficultName/'))
    ..createSync();
  unpack(archive, unpacked);
  try {
    await checkStarts(
      Directory.fromUri(unpacked.uri.resolve('MovieTracker')),
      clipboard: isInCi || options.contains('--clipboard'),
    );
  } on StartCheckFailed {
    exit(1);
  }

  packedApp.parent.createSync();
  archive.renameSync(packedApp.path);
  final megabytes = (packedApp.lengthSync() / 1e6).toStringAsFixed(1);
  stdout.writeln('Packed: dist/$archiveName ($megabytes MB)');
}

void _copy(Directory source, Directory target) {
  for (final entry in source.listSync()) {
    final path = target.uri.resolve(
      entry.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
    );
    if (entry is Directory) {
      _copy(entry, Directory.fromUri(path)..createSync());
    } else if (entry is File) {
      entry.copySync(path.toFilePath());
    }
  }
}
