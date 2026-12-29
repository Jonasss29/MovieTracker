/// Starts the packaged app the way users and tests do. This covers the native
/// runner, which has no tests of its own.
library;

import 'dart:convert';
import 'dart:io';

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
    int expected, [
    List<String> options = const [],
  ]) async {
    final process = await Process.start(command.first, [
      ...command.skip(1),
      '--self-test',
      ...options,
    ], workingDirectory: temp.path);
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

  await selfTest('relative path', _invalidPath, ['--data-dir', 'data']);
  await selfTest('missing path', _invalidPath, ['--data-dir']);

  File(folders.file).createSync();
  await selfTest('folder not writable', _notWritable, [
    '--data-dir',
    folders.file,
  ]);

  Directory(folders.used).createSync();
  File(_join(folders.used, 'movietracker.db')).createSync();
  await selfTest('folder with data', _holdsData, ['--data-dir', folders.used]);
  report(
    'folder with data stays as it was',
    File(_join(folders.used, '.lock')).existsSync() ? 'it was opened' : null,
  );

  await selfTest('own data folder', _passed, ['--data-dir', folders.own]);
  report(
    'data only in the own folder',
    !File(_join(folders.own, '.lock')).existsSync()
        ? 'nothing in ${folders.own}'
        // Temporary files may be there, they come from the invalid paths above.
        : File(_join(folders.normal, '.lock')).existsSync()
        ? '${folders.normal} was opened'
        : null,
  );

  await selfTest('normal start', _passed);
  report(
    'data next to the app',
    File(_join(folders.normal, '.lock')).existsSync()
        ? null
        : 'nothing in ${folders.normal}',
  );

  // The app clears old temporary files as soon as it holds the lock.
  final leftover = Directory(_join(folders.normal, 'runtime', 'leftover'))
    ..createSync();
  final running = await Process.start(command.first, command.skip(1).toList());
  running.stdout.drain<void>().ignore();
  running.stderr.drain<void>().ignore();
  try {
    report(
      'start without self-test',
      await _becomes(() async => !leftover.existsSync()) ? null : 'no result',
    );
    // On Linux the self-test itself waits for the window.
    if (Platform.isWindows) {
      report(
        'window with a neutral title',
        await _becomes(
              () async => await _windowTitle(running) == 'MovieTracker',
            )
            ? null
            : 'not found',
      );
    }
    await selfTest('second app', _inUse);
  } finally {
    running.kill(ProcessSignal.sigkill);
    await running.exitCode;
  }
  await selfTest('start after a crash', _passed);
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

/// Empty as long as there is no visible window.
Future<String> _windowTitle(Process process) async {
  final result = await Process.run('powershell', [
    '-NoProfile',
    '-Command',
    '(Get-Process -Id ${process.pid}).MainWindowTitle',
  ]);
  return '${result.stdout}'.trim();
}

String _join(String first, String second, [String? third]) =>
    [first, second, ?third].join(Platform.pathSeparator);
