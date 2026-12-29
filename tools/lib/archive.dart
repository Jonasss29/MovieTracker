/// Packs and unpacks with the `tar` that Windows and Linux bring along.
library;

import 'dart:io';

/// The full path, because Git Bash has a `tar` that knows no zip.
final _tar = Platform.isWindows
    ? '${Platform.environment['SystemRoot']}\\System32\\tar.exe'
    : 'tar';

/// Packs the folder [name] inside of [parent]. The ending of [archive] decides
/// about the format.
void pack(Directory parent, String name, File archive) {
  _run([
    // Otherwise the archive contains the name of the user who packed it.
    if (!Platform.isWindows) ...['--owner=0', '--group=0', '--numeric-owner'],
    '-a',
    '-cf',
    archive.absolute.path,
    name,
  ], parent);
}

void unpack(File archive, Directory target) =>
    _run(['-xf', archive.absolute.path], target);

void _run(List<String> arguments, Directory directory) {
  final result = Process.runSync(
    _tar,
    arguments,
    workingDirectory: directory.path,
  );
  if (result.exitCode != 0) {
    throw ProcessException(
      _tar,
      arguments,
      '${result.stderr}',
      result.exitCode,
    );
  }
}
