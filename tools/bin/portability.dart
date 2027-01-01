/// Shows that the packaged app changes nothing outside of its data folder:
/// `dart run tools/bin/portability.dart`. Pack the app first.
///
/// Opens a few windows. Linux needs `strace`, `bubblewrap` and a display,
/// Windows needs Process Monitor and asks for admin rights once.
library;

import 'dart:convert';
import 'dart:io';

import 'package:movietracker_tools/archive.dart';
import 'package:movietracker_tools/changes.dart';
import 'package:movietracker_tools/procmon.dart';
import 'package:movietracker_tools/project.dart';
import 'package:movietracker_tools/start_checks.dart';
import 'package:movietracker_tools/strace.dart';

Future<void> main() async {
  try {
    if (!packedApp.existsSync()) {
      _fail('app', 'pack it first with dart run tools/bin/package.dart');
    }
    final work = emptyFolder('app/build/portability/');
    if (Platform.isWindows) {
      await _watchOnWindows(work);
    } else {
      await Future.wait([
        _watchOnLinux(_subfolder(work, 'strace')),
        _lockOnLinux(_subfolder(work, 'bwrap')),
      ]);
    }
  } on StartCheckFailed {
    exitCode = 1;
  }
}

/// Records all starts and looks for changes in the wrong place.
Future<void> _watchOnLinux(Directory work) async {
  final app = _unpackApp(work);
  final logs = _subfolder(work, 'log');

  // Proves that forbidden changes do not go unnoticed.
  final forbidden = '${app.parent.path}/forbidden';
  await Process.run('strace', [
    ...strace('${logs.path}/control').skip(1),
    'bash',
    '-c',
    r'echo > "$0"; : <> /dev/tcp/127.0.0.1/9',
    forbidden,
  ]);
  await checkStarts(
    app,
    launcher: strace('${logs.path}/app'),
    label: 'strace: ',
    clipboard: isInCi,
  );

  // strace may need a moment longer than the app.
  final watch = Stopwatch()..start();
  final files = logs.listSync().cast<File>();
  Iterable<String> read(File file) => file.readAsLinesSync();
  while (files.any((file) => !isEnd(read(file).lastOrNull ?? ''))) {
    if (watch.elapsed.inSeconds > 10) {
      _fail('strace: recording', 'it is not complete');
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  List<Change> changes(String log) => [
    for (final file in files)
      if (file.uri.pathSegments.last.startsWith('$log.'))
        ...read(file).expand(readStrace),
  ];

  _checkControl('strace: ', changes('control'), [forbidden]);
  _checkApp('strace: ', app, changes('app'));
}

/// Shows that the app works if it cannot write anywhere else.
Future<void> _lockOnLinux(Directory work) async {
  final app = _unpackApp(work);
  final folders = dataFolders(app);
  // The app cannot create them in a folder that is read-only.
  for (final path in [folders.normal, folders.own]) {
    Directory(path).createSync();
  }
  final launcher = [
    'bwrap',
    ...['--ro-bind', '/', '/'],
    ...['--dev-bind', '/dev', '/dev'],
    ...['--proc', '/proc'],
    for (final path in _allowed(app)) ...['--bind-try', path, path],
    '--die-with-parent',
  ];

  final forbidden = File('${app.parent.path}/forbidden');
  final control = await Process.run(
    launcher.first,
    [...launcher.skip(1), 'touch', forbidden.path],
    environment: {'LC_ALL': 'C'},
  );
  if (control.exitCode == 0 || forbidden.existsSync()) {
    _fail('bwrap: control', 'other folders are not read-only');
  }
  if (!'${control.stderr}'.contains('Read-only file system')) {
    _fail('bwrap: control', '${control.stderr}');
  }
  stdout.writeln('ok     bwrap: control');
  await checkStarts(app, launcher: launcher, label: 'bwrap: ');
}

/// Records all starts and looks for changes in the wrong place.
Future<void> _watchOnWindows(Directory work) async {
  final app = _unpackApp(work);
  final recording = _subfolder(work, 'recording');
  final controls = [
    for (final name in ['forbidden before', 'forbidden after'])
      '${app.parent.path}\\$name',
  ];
  final reader = ProcmonReader({
    'app': executableIn(app),
    for (final path in controls) path: path,
  }, program: 'MovieTracker.exe');

  File file(String name) => File('${recording.path}\\$name');
  Future<void> waitFor(String name) async {
    final watch = Stopwatch()..start();
    while (!file(name).existsSync() && !file('done').existsSync()) {
      if (watch.elapsed.inMinutes >= 3) _fail('recording', 'no answer');
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (file('error').existsSync()) {
      _fail('recording', file('error').readAsStringSync().trim());
    }
  }

  await _startProcmon(recording);
  try {
    await waitFor('ready');
    try {
      // Before and after, so that nothing in between can be missing.
      await _changeForbiddenThings(controls.first);
      await checkStarts(app, clipboard: isInCi);
      await _changeForbiddenThings(controls.last);
    } finally {
      file('stop').createSync();
      await waitFor('done');
    }
    await file('recording.csv')
        .openRead()
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .forEach(reader.add);
  } on FormatException catch (error) {
    _fail('recording', error.message);
  } finally {
    // It shows what every other program did in the meantime.
    recording.deleteSync(recursive: true);
  }

  for (final path in controls) {
    _checkControl('', reader.changes[path]!, [path, _registryControl]);
  }
  _checkApp('', app, reader.changes['app']!);

  final traces = {
    for (final MapEntry(key: process, value: changes) in reader.others.entries)
      for (final change in judge(changes, allowed: [work.path]).forbidden)
        '$process: $change',
  };
  for (final trace in traces) {
    stdout.writeln('note   trace by another program: $trace');
  }
}

/// Records everything until a file called `stop` appears in [folder].
Future<void> _startProcmon(Directory folder) async {
  final procmon = [
    for (final path in Platform.environment['PATH']!.split(';'))
      for (final name in ['Procmon64.exe', 'procmon.exe'])
        if (path.isNotEmpty) File('$path\\$name'),
  ].where((file) => file.existsSync()).firstOrNull;
  if (procmon == null) {
    _fail(
      'recording',
      'Process Monitor is missing, install it with '
          'winget install Microsoft.Sysinternals.ProcessMonitor',
    );
  }
  final arguments = [
    '-NoProfile',
    ...['-ExecutionPolicy', 'Bypass'],
    ...['-File', root.resolve('tools/procmon.ps1').toFilePath()],
    // winget only puts a link into the PATH.
    ...['-Procmon', procmon.resolveSymbolicLinksSync()],
    ...['-Folder', folder.path],
    ...['-Caller', '$pid'],
  ].map((argument) => "'\"${argument.replaceAll("'", "''")}\"'");
  final start = await Process.run('powershell', [
    '-NoProfile',
    '-Command',
    'Start-Process powershell -Verb RunAs -WindowStyle Hidden '
        '-ArgumentList ${arguments.join(',')}',
  ]);
  if (start.exitCode != 0) {
    _fail('recording', 'Process Monitor needs admin rights');
  }
}

const _registryControl = r'HKCU\Software\MovieTrackerPortabilityTest';

/// Proves that forbidden changes do not go unnoticed.
Future<void> _changeForbiddenThings(String path) async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((socket) => socket.destroy());
  final key = _registryControl.replaceFirst(r'\', r':\');
  final result = await Process.run('powershell', [
    '-NoProfile',
    '-Command',
    r"$ErrorActionPreference = 'Stop'; "
        "Set-Content -LiteralPath '${path.replaceAll("'", "''")}' x; "
        "New-Item '$key' | Out-Null; Remove-Item '$key'; "
        "(New-Object Net.Sockets.TcpClient('127.0.0.1', ${server.port}))"
        '.Close()',
  ]);
  await server.close();
  if (result.exitCode != 0) _fail('control', '${result.stderr}');
}

void _checkControl(String label, List<Change> changes, List<String> places) {
  final missing = [
    for (final place in places)
      if (judge(changes, allowed: [place]).allowed == 0) withoutUser(place),
    if (!changes.any((change) => change.isNetwork)) 'network',
  ];
  if (missing.isNotEmpty) {
    _fail('${label}control', 'not recorded: ${missing.join(', ')}');
  }
  stdout.writeln('ok     ${label}control');
}

void _checkApp(String label, Directory app, List<Change> changes) {
  final verdict = judge(
    changes,
    allowed: _allowed(app),
    known: knownTraces.keys,
  );
  verdict.known.forEach(
    (path, count) => stdout.writeln(
      'note   ${label}known trace (${knownTraces[path]}): '
      '${withoutUser(path)}, $count changes',
    ),
  );
  if (verdict.allowed == 0) {
    _fail('${label}changes', 'the app was not recorded');
  }
  if (verdict.forbidden.isNotEmpty) {
    _fail(
      '${label}changes outside of the data folder',
      '\n${{for (final change in verdict.forbidden) '  $change'}.join('\n')}',
    );
  }
  stdout.writeln(
    'ok     ${label}all ${verdict.allowed} changes in the data folder',
  );
}

List<String> _allowed(Directory app) {
  final (:normal, :own, :used, :file) = dataFolders(app);
  return [normal, own, used, file];
}

Directory _unpackApp(Directory work) {
  final folder = _subfolder(work, difficultName);
  unpack(packedApp, folder);
  return Directory('${folder.path}${Platform.pathSeparator}MovieTracker');
}

Directory _subfolder(Directory parent, String name) => Directory(
  '${parent.absolute.path.replaceFirst(RegExp(r'[\\/]$'), '')}'
  '${Platform.pathSeparator}$name',
)..createSync();

Never _fail(String name, String problem) {
  stdout.writeln('FAILED $name: $problem');
  throw StartCheckFailed();
}
