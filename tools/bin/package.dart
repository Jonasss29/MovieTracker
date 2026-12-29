/// Builds the app and packs it for the system it runs on:
/// `dart run tools/bin/package.dart`.
///
/// The archive lands in `dist/`, but only if it contains no local paths and
/// the app starts from it. That needs a display and opens a few windows.
library;

import 'dart:io';

import 'package:movietracker_tools/archive.dart';
import 'package:movietracker_tools/package_content.dart';
import 'package:movietracker_tools/project.dart';
import 'package:movietracker_tools/start_checks.dart';

final _platform = Platform.isWindows ? 'windows' : 'linux';

Future<void> main() async {
  final name = 'MovieTracker-${_version()}-$_platform-x64';
  final archiveName = Platform.isWindows ? '$name.zip' : '$name.tar.gz';
  final result = File.fromUri(root.resolve('dist/$archiveName'));
  if (result.existsSync()) result.deleteSync();

  // Flutter leaves files of earlier builds in its output.
  final bundle = _emptyFolder(
    Platform.isWindows
        ? 'app/build/windows/x64/runner/Release/'
        : 'app/build/linux/x64/release/bundle/',
  );
  final build = await Process.start(
    flutter,
    ['build', _platform, '--release'],
    workingDirectory: root.resolve('app').toFilePath(),
    mode: ProcessStartMode.inheritStdio,
    runInShell: Platform.isWindows,
  );
  if (await build.exitCode != 0) exit(1);

  final work = _emptyFolder('app/build/package/');
  final app = Directory.fromUri(
    work.uri.resolve('content/MovieTracker/app-$_platform/'),
  )..createSync(recursive: true);
  _copy(bundle, app);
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

  final archive = File.fromUri(work.uri.resolve(archiveName));
  pack(app.parent.parent, 'MovieTracker', archive);
  final unpacked = Directory.fromUri(work.uri.resolve('Für Größe & 100 % 映画/'))
    ..createSync();
  unpack(archive, unpacked);
  try {
    await checkStarts(Directory.fromUri(unpacked.uri.resolve('MovieTracker')));
  } on StartCheckFailed {
    exit(1);
  }

  result.parent.createSync();
  archive.renameSync(result.path);
  final megabytes = (result.lengthSync() / 1e6).toStringAsFixed(1);
  stdout.writeln('Packed: dist/$archiveName ($megabytes MB)');
}

String _version() => RegExp(r'^version: (\S+)$', multiLine: true).firstMatch(
  File.fromUri(root.resolve('app/pubspec.yaml')).readAsStringSync(),
)![1]!;

Directory _emptyFolder(String path) {
  final folder = Directory.fromUri(root.resolve(path));
  try {
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  } on FileSystemException catch (error) {
    stdout.writeln('Is the app still running? $error');
    exit(1);
  }
  return folder..createSync(recursive: true);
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
