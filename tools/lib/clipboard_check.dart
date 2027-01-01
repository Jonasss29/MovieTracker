/// Looks from outside at what the packaged app copies.
library;

import 'dart:convert';
import 'dart:io';

import 'package:movietracker_tools/project.dart';

/// What the app copies with `--self-test=clipboard`, see
/// `app/lib/start/self_test.dart`.
const _text = 'https://example.org/self-test/é-映画-🎬';

/// Starts the app with [command] and checks that the system is asked not to
/// keep what it copies. Says what has been found out.
///
/// Overwrites the clipboard. Text that was there is put back, and with anything
/// else the check refuses to begin.
Future<({bool passed, String details})> checkClipboard(
  List<String> command, {
  required String dataDir,
}) => Platform.isWindows
    ? _checkOnWindows(command.single, dataDir)
    : _checkOnLinux([
        ...command,
        '--self-test=clipboard',
        '--data-dir',
        dataDir,
      ]);

Future<({bool passed, String details})> _checkOnWindows(
  String app,
  String dataDir,
) async {
  final program = File(app);
  final result = await Process.run('powershell', [
    '-NoProfile',
    ...['-ExecutionPolicy', 'Bypass'],
    ...['-File', root.resolve('tools/clipboard.ps1').toFilePath()],
    // In two parts, because the portability test takes every process with the
    // whole path in its command line for the app.
    ...['-AppFolder', program.parent.path],
    ...['-AppName', program.uri.pathSegments.last],
    ...['-DataDir', dataDir],
    ...['-Text', _text],
  ]);
  return (
    passed: result.exitCode == 0,
    details: '${result.stdout}${result.stderr}'.trim(),
  );
}

Future<({bool passed, String details})> _checkOnLinux(
  List<String> command,
) async {
  const hint = 'x-kde-passwordManagerHint';
  const plain = 'UTF8_STRING';
  final List<int>? before;
  try {
    before = await _read(plain);
    if (before == null && await _read('TARGETS') != null) {
      return (
        passed: false,
        details:
            'the clipboard holds something that could not be put back, '
            'copy any text first',
      );
    }
  } on ProcessException {
    return (passed: false, details: 'xclip is missing');
  }

  final app = await Process.start(command.first, command.skip(1).toList());
  final output = Future.wait([
    app.stdout.transform(utf8.decoder).join(),
    app.stderr.transform(utf8.decoder).join(),
  ]);
  final problems = <String>[];
  try {
    final watch = Stopwatch()..start();
    while (_decode(await _read(plain)) != _text) {
      if (watch.elapsed.inSeconds > 30) {
        problems.add('the text is not there');
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (problems.isEmpty && _decode(await _read(hint)) != 'secret') {
      problems.add('$hint is missing');
    }
  } finally {
    // xclip stays in the background, so nobody may wait for its output.
    final back = await Process.start('sh', [
      '-c',
      'exec xclip -selection clipboard -in > /dev/null 2>&1',
    ]);
    back.stdin.add(before ?? const []);
    await back.stdin.close();
    await back.exitCode;
  }
  // The app waits for somebody else to copy something, and then it ends.
  final code = await app.exitCode.timeout(
    const Duration(seconds: 10),
    onTimeout: () {
      app.kill(ProcessSignal.sigkill);
      return -1;
    },
  );
  if (code != 0) {
    problems.add('exit code $code\n${(await output).join()}');
  }
  return (
    passed: problems.isEmpty,
    details: problems.isEmpty ? 'with a hint' : problems.join(', '),
  );
}

/// What the clipboard has to offer as [target], null if nothing.
Future<List<int>?> _read(String target) async {
  final result = await Process.run('xclip', [
    ...['-selection', 'clipboard'],
    ...['-target', target],
    '-out',
  ], stdoutEncoding: null);
  return result.exitCode == 0 ? result.stdout as List<int> : null;
}

String? _decode(List<int>? bytes) =>
    bytes == null ? null : utf8.decode(bytes, allowMalformed: true);
