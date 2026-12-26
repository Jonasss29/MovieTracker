import 'dart:io';
import 'dart:isolate';

import 'package:sqlite3/sqlite3.dart' as raw;

import 'report.dart';
import 'task_db.dart';

const _rows = 5000;
const _rounds = 7;

/// Measures with cipher_memory_security ON or OFF, with a library far larger
/// than a realistic one. SQLCipher cannot switch the setting off again within a
/// process, so ON and OFF need separate runs.
Future<void> runDbPerfTask(Directory dir, Report report, {required bool secure}) async {
  final path = '${dir.path}/perf.db';
  final results = [for (var i = 0; i < _rounds; i++) await Isolate.run(() => _round(path, secure))];
  for (final name in results.first.keys) {
    final values = results.map((r) => r[name]!).toList()..sort();
    report.info(name, '${(values[values.length ~/ 2] / 1000).toStringAsFixed(2)} ms');
  }

  // Does locking really work? SQLCipher ignores failures, so read its log.
  final log = File('${dir.path}/sqlcipher.log');
  if (log.existsSync()) log.deleteSync();
  final file = File('${dir.path}/lock.db');
  if (file.existsSync()) file.deleteSync();
  final db = raw.sqlite3.open(file.path);
  db.select("PRAGMA cipher_log = '${log.path}'");
  db.select('PRAGMA cipher_log_level = TRACE');
  applyKey(db, newKeyHex());
  db.execute('PRAGMA cipher_memory_security = ${secure ? 'ON' : 'OFF'}');
  final state = db.select('PRAGMA cipher_memory_security').map((r) => r.values.join()).join();
  report.check('setting is active as requested', state == (secure ? '1' : '0'), state);
  db.execute('CREATE TABLE t (x TEXT)');
  for (var i = 0; i < 200; i++) {
    db.execute('INSERT INTO t VALUES (?)', ['note ' * 200]);
  }
  db.select('SELECT * FROM t');
  if (Platform.isLinux) {
    final status = File('/proc/self/status').readAsLinesSync();
    report.info('locked memory', status.firstWhere((l) => l.startsWith('VmLck')));
  }
  db.close();
  final lines = log.existsSync() ? log.readAsLinesSync() : const <String>[];
  report.check('log was written', lines.isNotEmpty, '${lines.length} lines');
  final lock = lines.where((l) => RegExp('mlock|VirtualLock', caseSensitive: false).hasMatch(l));
  final failed = lock.where((l) => RegExp('fail|error|returned', caseSensitive: false).hasMatch(l));
  report.info('lock messages', '${lock.length}, of these failed or returned a code: ${failed.length}');
  for (final line in {...lock.take(2), ...failed.take(3)}) {
    report.info('log', line.replaceAll(RegExp('0x[0-9a-fA-F]+|[0-9A-Fa-f]{12,16}'), '<ptr>'));
  }
}

Map<String, int> _round(String path, bool secure) {
  final file = File(path);
  if (file.existsSync()) file.deleteSync();
  final key = newKeyHex();
  final times = <String, int>{};
  void measure(String name, void Function() run) {
    final watch = Stopwatch()..start();
    run();
    times[name] = watch.elapsedMicroseconds;
  }

  raw.Database open() {
    final db = raw.sqlite3.open(path);
    applyKey(db, key);
    db.execute('PRAGMA cipher_memory_security = ${secure ? 'ON' : 'OFF'}');
    db.execute('PRAGMA journal_mode = DELETE');
    return db;
  }

  var db = open();
  db.execute('CREATE TABLE items (id INTEGER PRIMARY KEY, title TEXT, note TEXT)');
  final insert = db.prepare('INSERT INTO items (title, note) VALUES (?, ?)');
  measure('insert $_rows rows, one transaction', () {
    db.execute('BEGIN');
    for (var i = 0; i < _rows; i++) {
      insert.execute(['Example title $i', 'note ' * 40]);
    }
    db.execute('COMMIT');
  });
  measure('20 single saves', () {
    for (var i = 0; i < 20; i++) {
      insert.execute(['Single $i', 'x']);
    }
  });
  insert.close();
  db.close();
  measure('open and read first row', () {
    db = open();
    db.select('SELECT * FROM items LIMIT 1');
  });
  measure('read all rows', () => db.select('SELECT * FROM items'));
  measure('text search', () => db.select("SELECT id FROM items WHERE title LIKE '%4999%'"));
  db.close();
  return times;
}
