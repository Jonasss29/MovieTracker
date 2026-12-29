import 'dart:io';

import 'package:movietracker_core/src/paths.dart';

const databaseName = 'movietracker.db';

const _kept = 3;

/// `20261229-153000`, with a number if there are several in one second. Other
/// folders in `backups` do not count.
final _backupName = RegExp(r'^\d{8}-\d{6}(?:-\d+)?$');

/// Copies the database in [folder] into a folder of its own in `backups` and
/// keeps the three newest (SPEC.md §11.1).
///
/// The database must be closed. Throws a [FileSystemException] if the copy is
/// not complete, and then leaves all earlier backups alone.
void createBackup(String folder, DateTime now) {
  final backups = Directory(join(folder, 'backups'));
  final unfinished = Directory(join(backups.path, 'unfinished'));
  if (unfinished.existsSync()) unfinished.deleteSync(recursive: true);
  unfinished.createSync(recursive: true);
  copyVerified(
    File(join(folder, databaseName)),
    File(join(unfinished.path, databaseName)),
  );

  final finished = unfinished.renameSync(_freePath(backups, now));
  _deleteOld(backups, keep: finished.path);
}

/// Copies [source] and compares the result.
void copyVerified(File source, File target) {
  source.copySync(target.path);
  // Copying alone leaves the content in the cache of the system.
  final file = target.openSync(mode: FileMode.append);
  try {
    file.flushSync();
  } finally {
    file.closeSync();
  }
  final expected = source.readAsBytesSync();
  final actual = target.readAsBytesSync();
  var same = expected.length == actual.length;
  for (var i = 0; same && i < expected.length; i++) {
    same = expected[i] == actual[i];
  }
  if (!same) throw FileSystemException('The copy differs', target.path);
}

String _freePath(Directory backups, DateTime now) {
  // From 2026-12-29T15:30:00.000Z to 20261229-153000
  final name = now
      .toUtc()
      .toIso8601String()
      .replaceAll(RegExp('[-:]'), '')
      .substring(0, 15)
      .replaceFirst('T', '-');
  var path = join(backups.path, name);
  for (var i = 2; Directory(path).existsSync(); i++) {
    path = join(backups.path, '$name-$i');
  }
  return path;
}

/// [keep] always stays, even if the clock was set back and it looks old.
void _deleteOld(Directory backups, {required String keep}) {
  final others = [
    for (final entry in backups.listSync(followLinks: false))
      if (entry is Directory &&
          entry.path != keep &&
          _backupName.hasMatch(nameOf(entry.path)))
        entry,
  ]..sort((a, b) => b.path.compareTo(a.path));
  for (final old in others.skip(_kept - 1)) {
    try {
      old.deleteSync(recursive: true);
    } on FileSystemException {
      // Still open somewhere. The next backup tries again.
    }
  }
}
