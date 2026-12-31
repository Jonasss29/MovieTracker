import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/isolate.dart';
import 'package:sqlite3/sqlite3.dart';

/// Why data could not be read or saved (SPEC.md §13).
enum StorageProblem {
  /// The database is not readable anymore.
  damaged,

  /// There is a `bootstrap.json`, but no database.
  databaseMissing,

  /// The database is encrypted, but the `bootstrap.json` that is needed to
  /// unlock it is missing, damaged or belongs to another database.
  keysMissing,

  /// Unlocking needs more memory than there is.
  notEnoughMemory,

  /// A newer version of the app has changed the format.
  newerVersion,

  /// Changing the format has failed. Everything is as it was before.
  upgradeFailed,
  diskFull,

  /// The folder cannot be reached or written to, for example because the stick
  /// has been unplugged.
  unavailable,
  unexpected,
}

/// Never contains any content, unlike the errors of the database, which quote
/// the statement and its values.
class StorageException implements Exception {
  const StorageException(
    this.problem, {
    this.code,
    this.writtenBy,
    this.requiredMiB,
  });

  /// Translates [error], or returns null if it has nothing to do with storage.
  static StorageException? from(Object error) => switch (error) {
    StorageException() => error,
    // Errors from the isolate of the database arrive wrapped.
    DriftRemoteException(:final remoteCause) => from(remoteCause),
    // SQLite has already gone back on its own.
    CouldNotRollBackException(:final cause) => from(cause),
    SqliteException(:final resultCode, :final extendedResultCode) =>
      StorageException(switch (resultCode) {
        SqlError.SQLITE_CORRUPT ||
        SqlError.SQLITE_NOTADB => StorageProblem.damaged,
        SqlError.SQLITE_FULL => StorageProblem.diskFull,
        SqlError.SQLITE_CANTOPEN ||
        SqlError.SQLITE_IOERR ||
        SqlError.SQLITE_READONLY => StorageProblem.unavailable,
        _ => StorageProblem.unexpected,
      }, code: extendedResultCode),
    FileSystemException(:final osError) => StorageException(
      _diskFull.contains(osError?.errorCode)
          ? StorageProblem.diskFull
          : StorageProblem.unavailable,
      code: osError?.errorCode,
    ),
    _ => null,
  };

  final StorageProblem problem;

  /// Error code of SQLite or of the system.
  final int? code;

  /// Version of the app that has written the database last. Only for
  /// [StorageProblem.newerVersion].
  final String? writtenBy;

  /// Only for [StorageProblem.notEnoughMemory].
  final int? requiredMiB;

  @override
  String toString() => 'StorageException(${problem.name}, $code)';
}

/// ERROR_HANDLE_DISK_FULL and ERROR_DISK_FULL, or ENOSPC and EDQUOT.
final _diskFull = Platform.isWindows ? const {39, 112} : const {28, 122};

/// Runs [action] and lets errors of the storage through only as
/// [StorageException].
Future<T> guardStorage<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on Object catch (error, stackTrace) {
    final translated = StorageException.from(error);
    if (translated == null) rethrow;
    Error.throwWithStackTrace(translated, stackTrace);
  }
}
