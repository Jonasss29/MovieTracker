/// Runs all checks at the same time: `dart run tools/bin/check.dart`.
///
/// Names pick single checks: `dart run tools/bin/check.dart rules app`.
library;

import 'dart:io';

import 'package:movietracker_tools/rules.dart';

typedef _Result = ({bool passed, String output});

final _root = Directory.fromUri(Platform.script.resolve('../..'));
final _dart = Platform.resolvedExecutable;

/// The Flutter this Dart belongs to: `bin/cache/dart-sdk/bin/dart`.
final _flutter = File(_dart).parent.parent.parent.parent.uri
    .resolve(Platform.isWindows ? 'flutter.bat' : 'flutter')
    .toFilePath();

const _sources = ['app', 'packages', 'tools'];

final _checks = <String, Future<_Result> Function()>{
  'rules': _checkRules,
  'format': () => _run(_dart, [
    'format',
    '--output=none',
    '--set-exit-if-changed',
    ..._sources,
  ]),
  'analyze': () => _run(_dart, ['analyze', '--fatal-infos', ..._sources]),
  'core': () => _run(_dart, ['test'], 'packages/core'),
  'tools': () => _run(_dart, ['test'], 'tools'),
  'app': () => _run(_flutter, ['test', '--no-pub'], 'app'),
};

Future<void> main(List<String> names) async {
  final unknown = names.where((name) => !_checks.containsKey(name));
  if (unknown.isNotEmpty) {
    stderr.writeln('Unknown: ${unknown.join(', ')}');
    stderr.writeln('Available: ${_checks.keys.join(', ')}');
    exit(64);
  }

  // Everything else reads the generated texts, so this cannot run alongside.
  final texts = await _run(_flutter, ['gen-l10n'], 'app');
  if (!texts.passed) {
    stdout.writeln('FAILED gen-l10n\n${texts.output}');
    exit(1);
  }

  final results = await Future.wait([
    for (final name in names.isEmpty ? _checks.keys : names.toSet())
      _report(name, _checks[name]!),
  ]);
  if (results.contains(false)) exit(1);
}

Future<bool> _report(String name, Future<_Result> Function() check) async {
  final watch = Stopwatch()..start();
  final (:passed, :output) = await check();
  final seconds = (watch.elapsedMilliseconds / 1000).toStringAsFixed(1);
  final summary = output.trim();
  stdout.writeln(
    passed
        ? 'ok     $name (${seconds}s): ${summary.split('\n').last.trim()}'
        : 'FAILED $name (${seconds}s)\n$summary\n',
  );
  return passed;
}

Future<_Result> _run(
  String executable,
  List<String> arguments, [
  String directory = '.',
]) async {
  final result = await Process.run(
    executable,
    arguments,
    workingDirectory: _root.uri.resolve(directory).toFilePath(),
    runInShell: Platform.isWindows,
  );
  return (
    passed: result.exitCode == 0,
    output: '${result.stdout}${result.stderr}',
  );
}

Future<_Result> _checkRules() async {
  final files = <String, String>{};
  void add(File file) {
    final path = file.absolute.uri.path.substring(
      _root.absolute.uri.path.length,
    );
    files[path] = file.readAsStringSync();
  }

  for (final name in ['pubspec.yaml', 'pubspec.lock']) {
    add(File.fromUri(_root.uri.resolve(name)));
  }
  final overrides = File.fromUri(_root.uri.resolve('pubspec_overrides.yaml'));
  if (overrides.existsSync()) add(overrides);
  for (final source in _sources) {
    _collect(Directory.fromUri(_root.uri.resolve('$source/')), add);
  }

  final violations = checkFiles(files);
  return (
    passed: violations.isEmpty,
    output: violations.isEmpty
        ? '${files.length} files checked'
        : violations.join('\n'),
  );
}

void _collect(Directory directory, void Function(File) add) {
  const skipped = {'build', '.dart_tool', 'ephemeral', 'generated'};
  for (final entry in directory.listSync(followLinks: false)) {
    final name = entry.uri.pathSegments.lastWhere((part) => part.isNotEmpty);
    if (entry is Directory && !skipped.contains(name)) {
      _collect(entry, add);
    } else if (entry is File &&
        (name.endsWith('.dart') || name.startsWith('pubspec'))) {
      add(entry);
    }
  }
}
