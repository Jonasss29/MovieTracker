import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:movietracker_core/src/database/backup.dart';
import 'package:movietracker_core/src/database/database.dart';
import 'package:movietracker_core/src/database/tables.dart';
import 'package:movietracker_core/src/paths.dart';
import 'package:movietracker_core/src/storage_exception.dart';
import 'package:movietracker_core/src/uuid.dart';
import 'package:sqlite3/sqlite3.dart';

/// Lets tests open a database in another format.
typedef DatabaseFactory = AppDatabase Function(QueryExecutor executor);

/// Opens the database in [folder], creates it if there is none and brings it
/// to the current format. It runs in an isolate of its own.
///
/// Throws a [StorageException] and leaves the existing file alone if that does
/// not work (SPEC.md §13.1).
Future<AppDatabase> openDatabase(
  String folder, {
  required String appVersion,
  required DateTime now,
  int version = AppDatabase.currentVersion,
  DatabaseFactory create = AppDatabase.new,
}) => guardStorage(() async {
  await Isolate.run(
    () => guardStorage(() => _prepare(folder, now, version, create)),
  );
  final database = create(
    NativeDatabase.createInBackground(
      File(join(folder, databaseName)),
      setup: _configure,
    ),
  );
  try {
    await database.saveSetting(SettingKey.writtenBy, appVersion);
  } on Object {
    await database.close();
    rethrow;
  }
  return database;
});

/// Makes sure that there is a readable database in the current format.
///
/// A new database and one in a new format are written next to the old file and
/// only take its place when they are complete. So there is never a half
/// finished one, no matter when the app stops.
Future<void> _prepare(
  String folder,
  DateTime now,
  int version,
  DatabaseFactory create,
) async {
  final file = File(join(folder, databaseName));
  final next = File(join(folder, '$databaseName.new'));
  _deleteWithJournal(next);

  if (!file.existsSync()) {
    // SQLite would apply a journal without its database to the new one.
    _deleteWithJournal(file);
    await _write(next, create, isNew: true);
    next.renameSync(file.path);
    return;
  }

  if (_inspect(file, supported: version) == version) return;
  try {
    createBackup(folder, now);
    copyVerified(file, next);
    await _write(next, create);
    next.renameSync(file.path);
  } on Object catch (error) {
    try {
      _deleteWithJournal(next);
    } on FileSystemException {
      // The next start tries again.
    }
    throw StorageException(
      StorageProblem.upgradeFailed,
      code: StorageException.from(error)?.code,
    );
  }
}

/// Checks [file] and returns the version of its format. Opening it also undoes
/// a change that was interrupted by a crash.
int _inspect(File file, {required int supported}) {
  final database = sqlite3.open(file.path, mode: OpenMode.readWrite);
  try {
    _configure(database);
    final version = database.userVersion;
    if (version > supported) {
      throw StorageException(
        StorageProblem.newerVersion,
        writtenBy: _writtenBy(database),
      );
    }
    // Every database of this app has a version, because it only gets its name
    // when it is complete.
    if (version < 1 || !_isIntact(database)) {
      throw const StorageException(StorageProblem.damaged);
    }
    return version;
  } finally {
    database.close();
  }
}

String? _writtenBy(Database database) {
  try {
    final rows = database.select('SELECT value FROM settings WHERE key = ?', [
      SettingKey.writtenBy,
    ]);
    return rows.firstOrNull?['value'] as String?;
  } on SqliteException {
    return null;
  }
}

/// Creates the tables in [file] or changes them to the current format.
Future<void> _write(
  File file,
  DatabaseFactory create, {
  bool isNew = false,
}) async {
  final database = create(NativeDatabase(file, setup: _configure));
  try {
    // The first access runs the migration.
    if (isNew) {
      await database.saveSetting(SettingKey.deviceId, newUuid());
    } else {
      await database.customSelect('SELECT 1').get();
    }
  } finally {
    await database.close();
  }

  final check = sqlite3.open(file.path, mode: OpenMode.readWrite);
  try {
    _configure(check);
    if (!_isIntact(check)) {
      throw const StorageException(StorageProblem.damaged);
    }
  } finally {
    check.close();
  }
}

bool _isIntact(Database database) =>
    database.select('PRAGMA quick_check').single.values.single == 'ok' &&
    database.select('PRAGMA foreign_key_check').isEmpty;

void _configure(Database database) {
  // Dart can silently fall back to the SQLite of the system, which would not
  // encrypt anything.
  if (database.select('PRAGMA cipher_version').isEmpty) {
    throw StateError('SQLCipher is not loaded');
  }
  // PLAN.md §2.7: no files outside of the folder and only one at rest.
  database
    ..execute('PRAGMA temp_store = MEMORY')
    ..execute('PRAGMA journal_mode = DELETE')
    // Also survives a power failure right after saving.
    ..execute('PRAGMA synchronous = EXTRA')
    ..execute('PRAGMA secure_delete = ON')
    ..execute('PRAGMA foreign_keys = ON');
}

void _deleteWithJournal(File file) {
  for (final path in [file.path, '${file.path}-journal']) {
    final leftover = File(path);
    if (leftover.existsSync()) leftover.deleteSync();
  }
}
