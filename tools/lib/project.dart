/// Where the scripts in `tools/bin` find the repository, Flutter and the
/// packaged app.
library;

import 'dart:io';

final root = Platform.script.resolve('../../');

final dart = Platform.resolvedExecutable;

/// The Flutter this Dart belongs to: `bin/cache/dart-sdk/bin/dart`.
final flutterRoot = File(dart).parent.parent.parent.parent.parent;

final flutter = flutterRoot.uri
    .resolve(Platform.isWindows ? 'bin/flutter.bat' : 'bin/flutter')
    .toFilePath();

final platform = Platform.isWindows ? 'windows' : 'linux';

/// What `tools/bin/package.dart` creates.
final packedApp = File.fromUri(
  root.resolve(
    'dist/MovieTracker-${_version()}-$platform-x64.'
    '${Platform.isWindows ? 'zip' : 'tar.gz'}',
  ),
);

/// The packaged app is tested in a folder with everything that makes paths
/// difficult.
const difficultName = 'Für Größe & 100 % 映画';

String _version() => RegExp(r'^version: (\S+)$', multiLine: true).firstMatch(
  File.fromUri(root.resolve('app/pubspec.yaml')).readAsStringSync(),
)![1]!;

Directory emptyFolder(String path) {
  final folder = Directory.fromUri(root.resolve(path));
  try {
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  } on FileSystemException catch (error) {
    stdout.writeln('Is the app still running? $error');
    exit(1);
  }
  return folder..createSync(recursive: true);
}
