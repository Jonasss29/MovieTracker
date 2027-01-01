/// Starts the packaged app the way users and tests do. This covers the native
/// runner, which has no tests of its own.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Exit codes of `--self-test`, see `app/lib/start/self_test.dart`.
const _passed = 0;
const _invalidPath = 10;
const _notWritable = 11;
const _inUse = 12;
const _holdsData = 13;

const _timeLimit = Duration(seconds: 60);

class StartCheckFailed implements Exception {}

/// The app in [root], the unpacked folder `MovieTracker`.
String executableIn(Directory root) => _join(
  root.path,
  Platform.isWindows
      ? r'app-windows\MovieTracker.exe'
      : 'app-linux/MovieTracker',
);

/// The data folders of [checkStarts]. The app may change nothing else.
({String normal, String own, String used, String file}) dataFolders(
  Directory root,
) => (
  normal: _join(root.path, 'data'),
  own: _join(root.parent.path, 'Daten & Größe 100 % 映画'),
  used: _join(root.parent.path, 'used'),
  file: _join(root.parent.path, 'file'),
);

/// Checks the app in [root], the unpacked folder `MovieTracker`. It must not
/// have been started before. Throws [StartCheckFailed] at the first problem,
/// because the others would only wait for their time limit.
///
/// [launcher] is a command that starts the app, for example to watch it, and
/// [label] tells apart checks that run at the same time.
Future<void> checkStarts(
  Directory root, {
  List<String> launcher = const [],
  String label = '',
}) async {
  final command = [...launcher, executableIn(root)];
  final folders = dataFolders(root);
  final temp = root.parent;

  void report(String name, String? problem) {
    stdout.writeln(
      problem == null ? 'ok     $label$name' : 'FAILED $label$name: $problem',
    );
    if (problem != null) throw StartCheckFailed();
  }

  Future<void> selfTest(
    String name,
    int expected, {
    List<String> options = const [],
    Map<String, String> environment = const {},
  }) async {
    final process = await Process.start(
      command.first,
      [...command.skip(1), '--self-test', ...options],
      workingDirectory: temp.path,
      environment: environment,
    );
    final output = Future.wait([
      process.stdout.transform(utf8.decoder).join(),
      process.stderr.transform(utf8.decoder).join(),
    ]);
    final code = await process.exitCode.timeout(
      _timeLimit,
      onTimeout: () {
        process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    report(
      name,
      code == expected
          ? null
          : '${code == -1 ? 'no result' : 'exit code $code'} instead of '
                '$expected\n${(await output).join()}',
    );
  }

  await selfTest(
    'relative path',
    _invalidPath,
    options: ['--data-dir', 'data'],
  );
  await selfTest('missing path', _invalidPath, options: ['--data-dir']);

  File(folders.file).createSync();
  await selfTest(
    'folder not writable',
    _notWritable,
    options: ['--data-dir', folders.file],
  );

  Directory(folders.used).createSync();
  File(_join(folders.used, 'movietracker.db')).createSync();
  await selfTest(
    'folder with data',
    _holdsData,
    options: ['--data-dir', folders.used],
  );
  report(
    'folder with data stays as it was',
    File(_join(folders.used, '.lock')).existsSync() ? 'it was opened' : null,
  );

  await selfTest(
    'own data folder',
    _passed,
    options: ['--data-dir', folders.own],
  );
  report(
    'data only in the own folder',
    !File(_join(folders.own, '.lock')).existsSync()
        ? 'nothing in ${folders.own}'
        // Temporary files may be there, they come from the invalid paths above.
        : File(_join(folders.normal, '.lock')).existsSync()
        ? '${folders.normal} was opened'
        : null,
  );

  // OpenSSL would use these settings and fail. On Windows it ignores paths
  // with characters like the ones in [temp], which would prove nothing.
  final foreign = File(_join(temp.parent.path, 'openssl.cnf'))
    ..writeAsStringSync(_foreignOpenSslSettings);
  await selfTest(
    'foreign settings for OpenSSL',
    _passed,
    options: ['--data-dir', folders.own],
    environment: {
      'OPENSSL_CONF': foreign.path,
      'OPENSSL_MODULES': foreign.parent.path,
    },
  );

  await selfTest('normal start', _passed);
  report(
    'data next to the app',
    File(_join(folders.normal, '.lock')).existsSync()
        ? null
        : 'nothing in ${folders.normal}',
  );
  // Nobody could open them, because the self-test encrypts them.
  report('self-test leaves no data', switch ([
    for (final folder in [folders.own, folders.normal])
      for (final entry in Directory(folder).listSync())
        if (!const {'.lock', 'runtime'}.contains(_nameOf(entry))) entry.path,
  ]) {
    [] => null,
    final found => found.join(', '),
  });

  final database = File(_join(folders.normal, 'movietracker.db'));

  /// Starts the app without self-test and runs [use] when the data are open.
  Future<void> start(
    String name,
    Future<void> Function(Process app) use,
  ) async {
    // The app clears old temporary files when it holds the lock, and saves its
    // version when it opens the data.
    final leftover = Directory(_join(folders.normal, 'runtime', 'leftover'))
      ..createSync();
    final before = _changesOf(database);
    final app = await Process.start(command.first, command.skip(1).toList());
    app.stdout.drain<void>().ignore();
    app.stderr.drain<void>().ignore();
    try {
      final isOpen = await _becomes(
        () async => !leftover.existsSync() && _changesOf(database) != before,
      );
      report(name, isOpen ? null : 'the data were not opened');
      // On Linux the self-test itself waits for the window.
      if (Platform.isWindows) {
        report(
          '$name: window with a neutral title',
          await _becomes(
                () async =>
                    await _askWindow(app, 'MainWindowTitle') == 'MovieTracker',
              )
              ? null
              : 'not found',
        );
      }
      await use(app);
    } finally {
      app.kill(ProcessSignal.sigkill);
      await app.exitCode;
    }
  }

  await start('start without self-test', (_) => selfTest('second app', _inUse));
  // The one above has been killed.
  await start('start after a crash', (app) async {
    // There is no tool for that on Linux.
    if (!Platform.isWindows) return;
    await _askWindow(app, 'CloseMainWindow()');
    final code = await app.exitCode.timeout(_timeLimit, onTimeout: () => -1);
    report(
      'closing the window',
      code == 0
          ? null
          : code == -1
          ? 'the app is still running'
          : 'exit code $code',
    );
  });
}

/// Demands a module that does not exist.
const _foreignOpenSslSettings = '''
openssl_conf = start
[start]
providers = modules
[modules]
missing = missing_settings
[missing_settings]
module = missing-module
activate = 1
''';

/// How often [database] has been changed, which SQLite counts in the file
/// itself. Null if it does not exist.
int? _changesOf(File database) {
  if (!database.existsSync()) return null;
  final file = database.openSync();
  try {
    final header = file.readSync(28);
    return header.length < 28
        ? null
        : ByteData.sublistView(header).getUint32(24);
  } finally {
    file.closeSync();
  }
}

/// Waits until [condition] is true, but not forever.
Future<bool> _becomes(Future<bool> Function() condition) async {
  final watch = Stopwatch()..start();
  while (!await condition()) {
    if (watch.elapsed > _timeLimit) return false;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  return true;
}

/// Reads or calls a [member] of a process in PowerShell. The title is empty as
/// long as there is no visible window.
Future<String> _askWindow(Process process, String member) async {
  final result = await Process.run('powershell', [
    '-NoProfile',
    '-Command',
    '(Get-Process -Id ${process.pid}).$member',
  ]);
  return '${result.stdout}'.trim();
}

String _nameOf(FileSystemEntity entry) =>
    entry.path.split(Platform.pathSeparator).last;

String _join(String first, String second, [String? third]) =>
    [first, second, ?third].join(Platform.pathSeparator);
