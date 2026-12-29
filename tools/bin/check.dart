/// Runs all checks at the same time: `dart run tools/bin/check.dart`.
///
/// Names pick single checks: `dart run tools/bin/check.dart rules app`.
library;

import 'dart:io';

import 'package:movietracker_tools/project.dart';
import 'package:movietracker_tools/rules.dart';

typedef _Result = ({bool passed, String output});

const _sources = ['app', 'packages', 'tools'];

final _checks = <String, Future<_Result> Function()>{
  'generated': _checkGenerated,
  'rules': _checkRules,
  'format': () => _run(dart, [
    'format',
    '--output=none',
    '--set-exit-if-changed',
    ..._sources,
  ]),
  'analyze': () => _run(dart, ['analyze', '--fatal-infos', ..._sources]),
  'core': () => _run(dart, ['test'], 'packages/core'),
  'tools': () => _run(dart, ['test'], 'tools'),
  'app': () => _run(flutter, ['test', '--no-pub'], 'app'),
};

Future<void> main(List<String> names) async {
  final unknown = names.where((name) => !_checks.containsKey(name));
  if (unknown.isNotEmpty) {
    stderr.writeln('Unknown: ${unknown.join(', ')}');
    stderr.writeln('Available: ${_checks.keys.join(', ')}');
    exit(64);
  }

  final chosen = names.isEmpty ? _checks.keys.toSet() : names.toSet();
  Future<bool> report(String name) => _report(name, _checks[name]!);

  // Everything else reads the generated files, so this cannot run alongside.
  final (texts, generated) = await (
    _run(flutter, ['gen-l10n'], 'app'),
    chosen.remove('generated') ? report('generated') : Future.value(true),
  ).wait;
  if (!texts.passed) {
    stdout.writeln('FAILED gen-l10n\n${texts.output}');
    exit(1);
  }

  final results = await Future.wait(chosen.map(report));
  if (!generated || results.contains(false)) exit(1);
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
    workingDirectory: root.resolve(directory).toFilePath(),
    runInShell: Platform.isWindows,
  );
  return (
    passed: result.exitCode == 0,
    output: '${result.stdout}${result.stderr}',
  );
}

/// Generates the code for the database again. It is part of the repository,
/// because the first run takes half a minute.
Future<_Result> _checkGenerated() async {
  final file = File.fromUri(
    root.resolve('packages/core/lib/src/database/generated/database.g.dart'),
  );
  final before = file.existsSync() ? file.readAsStringSync() : '';
  // Compiling the generator ahead of time would take longer than it saves.
  final result = await _run(dart, [
    'run',
    'build_runner',
    'build',
    '--force-jit',
  ], 'packages/core');
  if (!result.passed || file.readAsStringSync() == before) return result;
  return (
    passed: false,
    output: 'database.g.dart was out of date. It is updated now, commit it.',
  );
}

Future<_Result> _checkRules() async {
  final files = <String, String>{};
  void add(File file) {
    final path = file.absolute.uri.path.substring(root.path.length);
    files[path] = file.readAsStringSync();
  }

  for (final name in ['pubspec.yaml', 'pubspec.lock']) {
    add(File.fromUri(root.resolve(name)));
  }
  final overrides = File.fromUri(root.resolve('pubspec_overrides.yaml'));
  if (overrides.existsSync()) add(overrides);
  for (final source in _sources) {
    _collect(Directory.fromUri(root.resolve('$source/')), add);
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
