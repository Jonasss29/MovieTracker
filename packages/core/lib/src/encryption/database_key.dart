import 'dart:convert';
import 'dart:ffi';

import 'package:movietracker_core/src/encryption/bootstrap.dart';
import 'package:sodium/sodium_sumo.dart';
import 'package:sqlite3/sqlite3.dart';

/// Opens the encrypted [database] with [key].
///
/// This never fails. If the key is wrong, the first access does.
void applyKey(Database database, SecureKey key) =>
    _executeWithKey(database, 'PRAGMA key = "x\'', key, '\'"');

/// Makes the file at [path] available as [name], encrypted with [key] or not
/// encrypted at all.
void attachDatabase(
  Database database,
  String path, {
  required String name,
  required SecureKey? key,
}) {
  final attach =
      "ATTACH DATABASE '${path.replaceAll("'", "''")}' AS $name KEY ";
  if (key == null) {
    database.execute("$attach''");
  } else {
    _executeWithKey(database, "$attach\"x'", key, "'\"");
  }
}

/// Runs a statement that contains [key] as hexadecimal digits. It only exists
/// in protected memory, never as text in Dart, which could not be cleared.
void _executeWithKey(
  Database database,
  String before,
  SecureKey key,
  String after,
) {
  const digits = '0123456789abcdef';
  final start = utf8.encode(before);
  final end = utf8.encode('$after\u0000');
  final statement = sodium.secureAlloc(
    start.length + key.length * 2 + end.length,
  );
  try {
    final result = statement.runUnlockedSync(writable: true, (out) {
      out.setAll(0, start);
      key.runUnlockedSync((bytes) {
        var i = start.length;
        for (final byte in bytes) {
          out[i++] = digits.codeUnitAt(byte >> 4);
          out[i++] = digits.codeUnitAt(byte & 15);
        }
      });
      out.setAll(out.length - end.length, end);
      return _sqlite3Exec(
        database.handle.cast(),
        out.address,
        nullptr,
        nullptr,
        nullptr,
      );
    });
    if (result != SqlError.SQLITE_OK) {
      throw SqliteException(
        extendedResultCode: result,
        message: 'The key was not accepted',
      );
    }
  } finally {
    statement.dispose();
  }
}

/// The package `sqlite3` only takes statements as text, and the finished
/// library does not offer `sqlite3_key`.
@Native<
  Int Function(
    Pointer<Void>,
    Pointer<Uint8>,
    Pointer<Void>,
    Pointer<Void>,
    Pointer<Void>,
  )
>(
  symbol: 'sqlite3_exec',
  assetId: 'package:sqlite3/src/ffi/libsqlite3.g.dart',
  isLeaf: true,
)
external int _sqlite3Exec(
  Pointer<Void> database,
  Pointer<Uint8> statement,
  Pointer<Void> callback,
  Pointer<Void> context,
  Pointer<Void> error,
);
