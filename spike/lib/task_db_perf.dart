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
  final results = [
    for (var i = 0; i < _rounds; i++) await Isolate.run(() => _round(path, secure)),
  ];
  for (final name in results.first.keys) {
    final values = results.map((r) => r[name]!).toList()..sort();
    report.info(name, '${(values[values.length ~/ 2] / 1000).toStringAsFixed(2)} ms');
  }

  final log = File('${dir.path}/sqlcipher-$secure.log');
  if (log.existsSync()) log.deleteSync();
  final db = raw.sqlite3.openInMemory();
  final logTarget = db.select("PRAGMA cipher_log = '${log.path}'");
  report.info('cipher_log', logTarget.map((r) => r.values.join()));
  db.execute('PRAGMA cipher_log_level = WARN');
  final state = db.select('PRAGMA cipher_memory_security').map((r) => r.values.join()).join();
  report.check('setting is active as requested', state == (secure ? '1' : '0'), state);
  db.close();
  await Isolate.run(() => _round(path, secure));
  final lines = log.existsSync() ? log.readAsLinesSync() : const <String>[];
  report.info('SQLCipher log lines at WARN', lines.length);
  for (final line in lines.map((l) => l.replaceAll(RegExp('0x[0-9a-fA-F]+|[0-9A-F]{16}'), '<ptr>')).take(4)) {
    report.info('log', line);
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
