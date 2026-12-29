/// Where the scripts in `tools/bin` find the repository and Flutter.
library;

import 'dart:io';

final root = Platform.script.resolve('../../');

final dart = Platform.resolvedExecutable;

/// The Flutter this Dart belongs to: `bin/cache/dart-sdk/bin/dart`.
final flutterRoot = File(dart).parent.parent.parent.parent.parent;

final flutter = flutterRoot.uri
    .resolve(Platform.isWindows ? 'bin/flutter.bat' : 'bin/flutter')
    .toFilePath();
