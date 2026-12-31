import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:movietracker_core/src/database/backup.dart';
import 'package:movietracker_core/src/database/data_files.dart';
import 'package:movietracker_core/src/database/database.dart';
import 'package:movietracker_core/src/database/tables.dart';
import 'package:movietracker_core/src/encryption/bootstrap.dart';
import 'package:movietracker_core/src/encryption/database_key.dart';
import 'package:movietracker_core/src/encryption/secret.dart';
import 'package:movietracker_core/src/paths.dart';
import 'package:movietracker_core/src/storage_exception.dart';
import 'package:movietracker_core/src/uuid.dart';
import 'package:sodium/sodium_sumo.dart';
import 'package:sqlite3/sqlite3.dart';

/// Lets tests open a database in another format.
typedef DatabaseFactory = AppDatabase Function(QueryExecutor executor);

/// Whether there are data in a folder, and whether they need a password.
enum LibraryState { empty, open, locked }

/// Also completes a change that was interrupted, see [DataFiles.settle].
///
/// Throws a [StorageException] and leaves the existing files alone if they
/// cannot be used (SPEC.md §13.1).
Future<LibraryState> readState(String folder) => Isolate.run(
  () => guardStorage(
    () async => switch (DataFiles(folder).settle()) {
      null => LibraryState.empty,
      PlainBootstrap() => LibraryState.open,
      EncryptedBootstrap() => LibraryState.locked,
    },
  ),
);

/// Creates the database in [folder], encrypted from the start if there is a
/// [protection].
Future<void> createDatabase(
  String folder, {
  Protection? protection,
  DatabaseFactory create = AppDatabase.new,
}) => Isolate.run(
  () => guardStorage(() => writeNewDatabase(folder, protection, create)),
);

/// The part of [createDatabase] that runs in an isolate of its own.
Future<void> writeNewDatabase(
  String folder,
  Protection? protection,
  DatabaseFactory create,
) => _replacing(folder, protection, (files, key) async {
  if (files.settle() != null) throw StateError('There are data already');
  await _write(files.nextDatabase, key, create, isNew: true);
});

/// Opens the database in [folder] and brings it to the current format. It runs
/// in an isolate of its own.
///
/// Throws a [WrongSecretException] if [secret] is missing or does not open it,
/// and a [StorageException] if it cannot be used. Both leave the existing files
/// alone (SPEC.md §13.1).
Future<AppDatabase> openDatabase(
  String folder, {
  required String appVersion,
  required DateTime now,
  Secret? secret,
  int version = AppDatabase.currentVersion,
  DatabaseFactory create = AppDatabase.new,
}) => guardStorage(() async {
  final key = await Isolate.run(
    () => guardStorage(
      () => prepareDatabase(folder, secret, now, version, create),
    ),
  );
  final database = create(
    NativeDatabase.createInBackground(
      File(join(folder, databaseName)),
      setup: _setUpWith(key),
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

/// A function of its own, so that it brings nothing else to the isolate.
DatabaseSetup _setUpWith(TransferrableSecureKey? moved) => (database) {
  final key = moved == null
      ? null
      : sodium.materializeTransferrableSecureKey(moved);
  try {
    _configure(database, key);
  } finally {
    key?.dispose();
  }
};

/// Makes sure that there is a readable database in the current format, and
/// returns its key. The part of [openDatabase] that runs in an isolate.
///
/// A database in a new format is written next to the old file and only takes
/// its place when it is complete. So there is never a half finished one, no
/// matter when the app stops.
Future<TransferrableSecureKey?> prepareDatabase(
  String folder,
  Secret? secret,
  DateTime now,
  int version,
  DatabaseFactory create,
) async {
  final files = DataFiles(folder);
  final bootstrap = files.settle();
  final key = switch (bootstrap) {
    null => throw StateError('There are no data yet'),
    PlainBootstrap() => null,
    EncryptedBootstrap() => bootstrap.unlock(
      secret ?? (throw const WrongSecretException()),
    ),
  };
  try {
    if (_inspect(files.database, key, supported: version) != version) {
      await _upgrade(files, key, now, create);
    }
    if (bootstrap is EncryptedBootstrap) {
      updateBackups(folder, bootstrap);
      _deleteUnwantedBackups(files, key);
    }
    return key == null ? null : sodium.createTransferrableSecureKey(key);
  } finally {
    key?.dispose();
  }
}

Future<void> _upgrade(
  DataFiles files,
  SecureKey? key,
  DateTime now,
  DatabaseFactory create,
) async {
  try {
    createBackup(files.folder, now);
    copyVerified(files.database, files.nextDatabase);
    await _write(files.nextDatabase, key, create);
    files.nextDatabase.renameSync(files.database.path);
  } on Object catch (error) {
    try {
      files.discardNext();
    } on FileSystemException {
      // The next start tries again.
    }
    throw StorageException(
      StorageProblem.upgradeFailed,
      code: StorageException.from(error)?.code,
    );
  }
}

/// The user has already agreed to it when the data were encrypted. That it
/// happens here means that the new password has really opened them.
void _deleteUnwantedBackups(DataFiles files, SecureKey? key) {
  final database = sqlite3.open(files.database.path, mode: OpenMode.readWrite);
  try {
    _configure(database, key);
    final rows = database.select('SELECT value FROM settings WHERE key = ?', [
      SettingKey.backupCleanup,
    ]);
    final cleanup = BackupCleanup.values
        .asNameMap()[rows.firstOrNull?['value']];
    if (cleanup == null) return;
    if (deleteBackups(files.folder, cleanup, databaseId: files.databaseId!)) {
      database.execute('DELETE FROM settings WHERE key = ?', [
        SettingKey.backupCleanup,
      ]);
    }
  } finally {
    database.close();
  }
}

/// Returns the key of the database in [folder], or null if it is not encrypted.
///
/// Throws a [WrongSecretException] if [secret] does not fit.
Future<TransferrableSecureKey?> unlockDatabase(String folder, Secret secret) =>
    Isolate.run(
      () => guardStorage(() async {
        final bootstrap = DataFiles(folder).settle();
        if (bootstrap is! EncryptedBootstrap) return null;
        final key = bootstrap.unlock(secret);
        final moved = sodium.createTransferrableSecureKey(key);
        key.dispose();
        return moved;
      }),
    );

/// Writes the database in [folder] again, encrypted with a new key if there is
/// a [protection] and not encrypted otherwise. It must be closed, [key] is the
/// current one.
///
/// Creates a backup before if there is a [backupTime]. The next [openDatabase]
/// does the [cleanup].
Future<void> convertDatabase(
  String folder, {
  required TransferrableSecureKey? key,
  required Protection? protection,
  DateTime? backupTime,
  BackupCleanup? cleanup,
}) => Isolate.run(
  () => guardStorage(() async {
    final current = key == null
        ? null
        : sodium.materializeTransferrableSecureKey(key);
    try {
      await writeConverted(folder, current, protection, backupTime, cleanup);
    } finally {
      current?.dispose();
    }
  }),
);

/// The part of [convertDatabase] that runs in an isolate of its own.
Future<void> writeConverted(
  String folder,
  SecureKey? key,
  Protection? protection,
  DateTime? backupTime,
  BackupCleanup? cleanup,
) => _replacing(folder, protection, (files, newKey) async {
  files.settle();
  if (backupTime != null) createBackup(folder, backupTime);
  final database = sqlite3.open(files.database.path);
  try {
    _configure(database, key);
    attachDatabase(
      database,
      files.nextDatabase.path,
      name: 'next',
      key: newKey,
    );
    database
      ..execute('PRAGMA next.synchronous = EXTRA')
      ..execute("SELECT sqlcipher_export('next')")
      // The export leaves it out.
      ..execute('PRAGMA next.user_version = ${database.userVersion}');
    if (!_isComplete(database)) {
      throw const StorageException(StorageProblem.damaged);
    }
    if (cleanup != null) {
      database.execute(
        'REPLACE INTO next.settings (key, value) VALUES (?, ?)',
        [SettingKey.backupCleanup, cleanup.name],
      );
    } else if (newKey == null) {
      database.execute('DELETE FROM next.settings WHERE key = ?', [
        SettingKey.backupCleanup,
      ]);
    }
    database.execute('DETACH DATABASE next');
  } finally {
    database.close();
  }
  _verify(files.nextDatabase, newKey);
});

/// Lets [write] create a database next to the current one and puts it in its
/// place, together with a new `bootstrap.json`.
Future<void> _replacing(
  String folder,
  Protection? protection,
  Future<void> Function(DataFiles files, SecureKey? key) write,
) async {
  final files = DataFiles(folder);
  final key = protection == null ? null : sodium.secureRandom(databaseKeyBytes);
  try {
    await write(files, key);
    files.replace(
      protection == null
          ? const PlainBootstrap()
          : EncryptedBootstrap.create(
              key!,
              databaseId: files.nextDatabaseId!,
              protection: protection,
            ),
    );
  } on Object {
    try {
      files.settle();
    } on Object {
      // The next start tries again.
    }
    rethrow;
  } finally {
    key?.dispose();
  }
}

/// Changes what opens the database in [folder], but not its key, so that it can
/// stay open. Backups with the same key change as well.
///
/// Throws a [WrongSecretException] if [current] does not open it.
Future<void> changeSecrets(
  String folder, {
  required Secret current,
  Password? password,
  RecoveryKey? recoveryKey,
  KdfCost cost = KdfCost.standard,
}) => Isolate.run(
  () => guardStorage(
    () async => writeSecrets(folder, current, password, recoveryKey, cost),
  ),
);

/// The part of [changeSecrets] that runs in an isolate of its own.
void writeSecrets(
  String folder,
  Secret current,
  Password? password,
  RecoveryKey? recoveryKey,
  KdfCost cost,
) {
  final files = DataFiles(folder);
  var bootstrap = files.settle();
  if (bootstrap is! EncryptedBootstrap) {
    throw StateError('The data are not encrypted');
  }
  final key = bootstrap.unlock(current);
  try {
    if (password != null) {
      bootstrap = bootstrap.withPassword(key, password, cost);
    }
    if (recoveryKey != null) {
      bootstrap = bootstrap.withRecoveryKey(key, recoveryKey);
    }
  } finally {
    key.dispose();
  }
  files.saveBootstrap(bootstrap);
  updateBackups(folder, bootstrap);
}

/// Checks [file] and returns the version of its format. Opening it also undoes
/// a change that was interrupted by a crash.
int _inspect(File file, SecureKey? key, {required int supported}) {
  final database = sqlite3.open(file.path, mode: OpenMode.readWrite);
  try {
    _configure(database, key);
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
  SecureKey? key,
  DatabaseFactory create, {
  bool isNew = false,
}) async {
  final database = create(
    NativeDatabase(file, setup: (database) => _configure(database, key)),
  );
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

  _verify(file, key);
}

/// Opens [file] again and throws a [StorageException] if it is damaged.
void _verify(File file, SecureKey? key) {
  final database = sqlite3.open(file.path, mode: OpenMode.readWrite);
  try {
    _configure(database, key);
    if (!_isIntact(database)) {
      throw const StorageException(StorageProblem.damaged);
    }
  } finally {
    database.close();
  }
}

/// Whether the attached database `next` has everything that [database] has.
bool _isComplete(Database database) {
  List<Row> schema(String name) => database.select(
    'SELECT type, name, sql FROM $name.sqlite_schema ORDER BY type, name',
  );
  final expected = schema('main');
  final actual = schema('next');
  if ('$expected' != '$actual') return false;
  return expected.where((row) => row['type'] == 'table').every((row) {
    int count(String name) =>
        database
                .select('SELECT count(*) FROM $name."${row['name']}"')
                .single
                .values
                .single!
            as int;
    return count('main') == count('next');
  });
}

bool _isIntact(Database database) =>
    database.select('PRAGMA quick_check').single.values.single == 'ok' &&
    database.select('PRAGMA foreign_key_check').isEmpty;

/// Prepares [database] for everything else. It is not encrypted if there is no
/// [key].
void _configure(Database database, SecureKey? key) {
  // Dart can silently fall back to the SQLite of the system, which would not
  // encrypt anything.
  if (database.select('PRAGMA cipher_version').isEmpty) {
    throw StateError('SQLCipher is not loaded');
  }
  database
    // It writes errors to the console otherwise.
    ..execute('PRAGMA cipher_log_level = NONE')
    // Clears memory after use and keeps it out of the swap file.
    ..execute('PRAGMA cipher_memory_security = ON');
  if (key != null) applyKey(database, key);
  // PLAN.md §2.7: no files outside of the folder and only one at rest.
  database
    ..execute('PRAGMA temp_store = MEMORY')
    ..execute('PRAGMA journal_mode = DELETE')
    // Also survives a power failure right after saving.
    ..execute('PRAGMA synchronous = EXTRA')
    ..execute('PRAGMA secure_delete = ON')
    ..execute('PRAGMA foreign_keys = ON');
}
