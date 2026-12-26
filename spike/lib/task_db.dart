import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' as raw;

import 'report.dart';

const _marker = 'SPIKE-MARKER-Example-Title';

/// Written without drift_dev: the spike only needs the executor, not codegen.
class SpikeDb extends GeneratedDatabase {
  SpikeDb(super.executor);

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => customStatement(
      'CREATE TABLE items (id INTEGER PRIMARY KEY, title TEXT NOT NULL)',
    ),
  );
}

String newKeyHex() {
  final random = Random.secure();
  return List.generate(32, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

/// A raw 256-bit key skips SQLCipher's own PBKDF2 (the app derives keys itself).
void applyKey(raw.Database db, String keyHex) {
  // Dart can silently fall back to the system SQLite; that would store plaintext.
  final version = db.select('PRAGMA cipher_version');
  if (version.isEmpty) throw StateError('SQLCipher is not loaded');
  db.execute("PRAGMA key = \"x'$keyHex'\"");
}

SpikeDb openDb(File file, String keyHex) => SpikeDb(
  NativeDatabase.createInBackground(
    file,
    setup: (db) {
      applyKey(db, keyHex);
      db.execute('PRAGMA journal_mode = DELETE');
    },
  ),
);

Future<void> runDbTask(Directory dir, Report report) async {
  final file = File('${dir.path}/spike.db');
  for (final f in [file, File('${file.path}-journal'), File('${file.path}-wal')]) {
    if (f.existsSync()) f.deleteSync();
  }
  final key = newKeyHex();

  final memory = raw.sqlite3.openInMemory();
  String pragma(String name) =>
      memory.select('PRAGMA $name').map((r) => r.values.join()).join(', ');
  final cipherVersion = pragma('cipher_version');
  report.check('cipher_version is reported', cipherVersion.isNotEmpty, cipherVersion);
  report.info('sqlite version', raw.sqlite3.version.libVersion);
  memory.execute("PRAGMA key = 'test'");
  report.info('cipher_provider', pragma('cipher_provider'));
  report.info('cipher_provider_version', pragma('cipher_provider_version'));
  report.info('compile options', pragma('compile_options'));
  memory.close();

  final db = openDb(file, key);
  await db.customInsert('INSERT INTO items (title) VALUES (?)', variables: [Variable(_marker)]);
  final settings = await db.customSelect('PRAGMA cipher_settings').get();
  report.info('cipher_settings', settings.map((r) => r.data.values.join()).join(' '));
  final journal = await db.customSelect('PRAGMA journal_mode').getSingle();
  report.check('journal_mode is delete', journal.data.values.first == 'delete', journal.data);
  await db.close();

  final bytes = file.readAsBytesSync();
  final text = latin1.decode(bytes);
  report.info('file size', bytes.length);
  report.check('no SQLite header', !text.startsWith('SQLite format 3'));
  report.check('no plaintext marker', !text.contains(_marker));
  report.check('no plaintext schema', !text.contains('CREATE TABLE'));
  final entropy = _entropy(bytes);
  report.check('entropy looks encrypted', entropy > 7.9, '${entropy.toStringAsFixed(3)} bit/byte');
  report.check(
    'no leftover journal files',
    dir.listSync().where((e) => e.path.contains('spike.db-')).isEmpty,
  );

  report.check('wrong key is rejected', _openError(file, newKeyHex()) == 26, 'code 26 = NOTADB');
  report.check('missing key is rejected', _openError(file, null) == 26);

  final reopened = openDb(file, key);
  final rows = await reopened.customSelect('SELECT title FROM items').get();
  report.check('correct key reads the record', rows.single.data['title'] == _marker);
  final integrity = await reopened.customSelect('PRAGMA cipher_integrity_check').get();
  report.check('cipher_integrity_check is clean', integrity.isEmpty, integrity.map((r) => r.data));
  await reopened.close();

  if (Platform.isLinux) {
    final appDir = File(Platform.resolvedExecutable).parent.path;
    final libs = File('/proc/self/maps')
        .readAsLinesSync()
        .map((l) => l.split(RegExp(r'\s+')).skip(5).join(' '))
        .where((p) => RegExp('sqlite|sqlcipher|libcrypto|libssl').hasMatch(p))
        .toSet();
    report.check(
      'SQLCipher comes from the app folder',
      libs.any((p) => p.startsWith('$appDir/')),
    );
    report.info('sqlite/openssl libraries mapped', libs.map((p) => p.replaceFirst(appDir, '<app>')));
  }
}

int? _openError(File file, String? keyHex) {
  final db = raw.sqlite3.open(file.path);
  try {
    if (keyHex != null) applyKey(db, keyHex);
    db.select('SELECT count(*) FROM sqlite_master');
    return null;
  } on raw.SqliteException catch (e) {
    return e.resultCode;
  } finally {
    db.close();
  }
}

double _entropy(List<int> bytes) {
  final counts = List.filled(256, 0);
  for (final b in bytes) {
    counts[b]++;
  }
  return counts
      .where((c) => c > 0)
      .map((c) => c / bytes.length)
      .fold(0.0, (sum, p) => sum - p * log(p) / ln2);
}
