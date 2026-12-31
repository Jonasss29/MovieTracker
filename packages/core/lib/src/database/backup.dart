import 'dart:io';

import 'package:movietracker_core/src/database/data_files.dart';
import 'package:movietracker_core/src/encryption/bootstrap.dart';
import 'package:movietracker_core/src/paths.dart';

const _backups = 'backups';
const _unfinished = 'unfinished';
const _kept = 3;

/// `20261229-153000`, with a number if there are several in one second. Other
/// folders in `backups` do not count.
final _backupName = RegExp(r'^\d{8}-\d{6}(?:-\d+)?$');

/// Which backups the user does not want to keep when the data get encrypted
/// (SPEC.md §10.4).
enum BackupCleanup {
  /// The ones that are not encrypted.
  plain,

  /// The ones with another key than the database.
  others,
}

/// Copies the database in [folder] and its `bootstrap.json` into a folder of
/// their own in `backups` and keeps the three newest (SPEC.md §11.1).
///
/// The database must be closed. Throws a [FileSystemException] if the copy is
/// not complete, and then leaves all earlier backups alone.
void createBackup(String folder, DateTime now) {
  final backups = Directory(join(folder, _backups));
  final unfinished = Directory(join(backups.path, _unfinished));
  if (unfinished.existsSync()) unfinished.deleteSync(recursive: true);
  unfinished.createSync(recursive: true);
  final source = DataFiles(folder);
  final target = DataFiles(unfinished.path);
  copyVerified(source.database, target.database);
  copyVerified(source.bootstrap, target.bootstrap);

  final finished = unfinished.renameSync(_freePath(backups, now));
  _deleteOld(backups, keep: finished.path);
}

/// Gives [bootstrap] to all backups of the same database, so that the old
/// password does not open them anymore.
void updateBackups(String folder, EncryptedBootstrap bootstrap) {
  final content = bootstrap.encode();
  for (final backup in _allBackups(folder)) {
    final files = DataFiles(backup.path);
    try {
      if (files.databaseId != bootstrap.databaseId) continue;
      files.discardNext();
      if (files.bootstrap.existsSync() &&
          sameBytes(files.bootstrap.readAsBytesSync(), content)) {
        continue;
      }
      files.saveBootstrap(bootstrap);
    } on FileSystemException {
      // Still open somewhere. The next start tries again.
    }
  }
}

/// Deletes the backups the user does not want to keep. [databaseId] is the one
/// of the current database. Returns false if some are left.
bool deleteBackups(
  String folder,
  BackupCleanup cleanup, {
  required String databaseId,
}) {
  var done = true;
  for (final backup in _allBackups(folder)) {
    try {
      final id = DataFiles(backup.path).databaseId;
      final unwanted = switch (cleanup) {
        BackupCleanup.plain => id == plainDatabaseId,
        BackupCleanup.others => id != null && id != databaseId,
      };
      if (unwanted || nameOf(backup.path) == _unfinished) {
        backup.deleteSync(recursive: true);
      }
    } on FileSystemException {
      // Still open somewhere.
      done = false;
    }
  }
  return done;
}

/// Also the ones that do not count for the three newest.
List<Directory> _allBackups(String folder) {
  final backups = Directory(join(folder, _backups));
  if (!backups.existsSync()) return const [];
  return backups.listSync(followLinks: false).whereType<Directory>().toList();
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
  if (!sameBytes(source.readAsBytesSync(), target.readAsBytesSync())) {
    throw FileSystemException('The copy differs', target.path);
  }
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
