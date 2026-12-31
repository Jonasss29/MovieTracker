import 'dart:io';
import 'dart:typed_data';

import 'package:movietracker_core/src/encryption/bootstrap.dart';
import 'package:movietracker_core/src/paths.dart';
import 'package:movietracker_core/src/storage_exception.dart';

const databaseName = 'movietracker.db';
const bootstrapName = 'bootstrap.json';

/// The database in a folder and the `bootstrap.json` that belongs to it.
///
/// Without the other, an encrypted database is worthless. No system replaces
/// two files at once, so both can be told apart by the id of the database. No
/// matter where a change stops, [settle] finds two that fit.
class DataFiles {
  DataFiles(this.folder);

  final String folder;

  late final database = File(join(folder, databaseName));
  late final bootstrap = File(join(folder, bootstrapName));

  /// What is going to take the place of [database] when it is complete.
  late final nextDatabase = File('${database.path}.new');
  late final _nextBootstrap = File('${bootstrap.path}.new');

  /// The id of [database], or null if it is missing or too short.
  String? get databaseId => _idOf(database);

  /// The id of [nextDatabase], or null if it is missing or too short.
  String? get nextDatabaseId => _idOf(nextDatabase);

  /// Completes an interrupted change or removes what it has left. Returns null
  /// if there are no data yet.
  ///
  /// Throws a [StorageException] and leaves everything alone if nothing fits.
  Bootstrap? settle() {
    final id = databaseId;
    final current = _read(bootstrap);
    if (current != null && current.databaseId == id) {
      discardNext();
      return current;
    }

    // Stopped between the two steps of [replace].
    final next = _read(_nextBootstrap);
    if (next != null && next.databaseId == id) {
      _nextBootstrap.renameSync(bootstrap.path);
      discardNext();
      return next;
    }
    // The same, but the file system has saved the second step first.
    if (current != null &&
        current.databaseId == nextDatabaseId &&
        !_journalOf(nextDatabase).existsSync()) {
      nextDatabase.renameSync(database.path);
      discardNext();
      return current;
    }

    if (!database.existsSync()) {
      if (bootstrap.existsSync()) {
        throw const StorageException(StorageProblem.databaseMissing);
      }
      discardNext();
      // SQLite would apply it to the new database.
      _delete(_journalOf(database));
      return null;
    }
    if (id == plainDatabaseId && current == null) {
      saveBootstrap(const PlainBootstrap());
      discardNext();
      return const PlainBootstrap();
    }
    throw StorageException(
      id == null || current is PlainBootstrap
          ? StorageProblem.damaged
          : StorageProblem.keysMissing,
    );
  }

  /// Replaces [database] with [nextDatabase], and the old `bootstrap.json` with
  /// [next]. The new database must be complete and closed.
  void replace(Bootstrap next) {
    if (next.databaseId != nextDatabaseId) {
      throw StateError('The bootstrap file is for another database');
    }
    _writeNext(next);
    nextDatabase.renameSync(database.path);
    _nextBootstrap.renameSync(bootstrap.path);
  }

  /// Replaces only the `bootstrap.json`.
  void saveBootstrap(Bootstrap next) {
    _writeNext(next);
    _nextBootstrap.renameSync(bootstrap.path);
  }

  /// Removes everything that has not taken its place yet.
  void discardNext() {
    _delete(nextDatabase);
    _delete(_journalOf(nextDatabase));
    _delete(_nextBootstrap);
  }

  void _writeNext(Bootstrap next) {
    final bytes = next.encode();
    _nextBootstrap.writeAsBytesSync(bytes, flush: true);
    if (!sameBytes(_nextBootstrap.readAsBytesSync(), bytes)) {
      throw FileSystemException('The copy differs', _nextBootstrap.path);
    }
  }
}

File _journalOf(File database) => File('${database.path}-journal');

void _delete(File file) {
  if (file.existsSync()) file.deleteSync();
}

Bootstrap? _read(File file) =>
    file.existsSync() ? Bootstrap.tryParse(file.readAsBytesSync()) : null;

/// Never call this during a transaction: on Linux, closing the file releases
/// all locks that this process has on it, including those of SQLite.
String? _idOf(File file) {
  if (!file.existsSync()) return null;
  final opened = file.openSync();
  try {
    final start = opened.readSync(16);
    return start.length < 16 ? null : databaseIdOf(start);
  } finally {
    opened.closeSync();
  }
}

bool sameBytes(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
