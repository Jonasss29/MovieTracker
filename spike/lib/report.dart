import 'dart:io';

/// Collects results and writes them to a file after every line, so a crash
/// still leaves the results so far.
class Report {
  Report(this._file) {
    _file.writeAsStringSync('');
    info('mode', const bool.fromEnvironment('dart.vm.product') ? 'release' : 'debug/profile');
    info('os', '${Platform.operatingSystem} ${Platform.operatingSystemVersion}');
    info('dart', Platform.version);
  }

  final File _file;
  bool passed = true;

  void info(String name, Object? value) => _write('     $name: $value');

  void check(String name, bool ok, [Object? detail]) {
    if (!ok) passed = false;
    _write('${ok ? 'ok  ' : 'FAIL'} $name${detail == null ? '' : ' [$detail]'}');
  }

  void finish() => _write(passed ? 'PASSED' : 'FAILED');

  void _write(String line) =>
      _file.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
}
