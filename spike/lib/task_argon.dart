import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as dart_crypto;
import 'package:sodium/sodium_sumo.dart';

import 'report.dart';

const _password = 'correct horse battery staple';
const _repeats = 3;
final _salt = Uint8List.fromList(List.generate(16, (i) => i));

typedef _Result = ({Uint8List hash, int ms});

/// Runs in its own isolate each time, like the app would.
Future<_Result> _sodium(int mib, int ops) => Isolate.run(() async {
  final sodium = await SodiumSumoInit.init();
  final watch = Stopwatch()..start();
  final key = sodium.crypto.pwhash.callStr(
    outLen: 32,
    password: _password,
    salt: _salt,
    opsLimit: ops,
    memLimit: mib * 1024 * 1024,
    alg: CryptoPwhashAlgorithm.argon2id13,
  );
  final ms = watch.elapsedMilliseconds;
  final hash = key.extractBytes();
  key.dispose();
  return (hash: hash, ms: ms);
});

Future<_Result> _dart(int mib, int ops, int lanes) => Isolate.run(() async {
  final watch = Stopwatch()..start();
  final key = await dart_crypto.Argon2id(
    parallelism: lanes,
    memory: mib * 1024,
    iterations: ops,
    hashLength: 32,
  ).deriveKey(secretKey: dart_crypto.SecretKey(utf8.encode(_password)), nonce: _salt);
  final hash = Uint8List.fromList(await key.extractBytes());
  return (hash: hash, ms: watch.elapsedMilliseconds);
});

Future<Uint8List> _measure(Report report, String name, Future<_Result> Function() run) async {
  final results = [for (var i = 0; i < _repeats; i++) await run()];
  final times = results.map((r) => r.ms).toList()..sort();
  report.info(name, '${times[times.length ~/ 2]} ms (${times.join(' / ')})');
  return results.first.hash;
}

Future<void> runArgonTask(Report report) async {
  report.info('processors', Platform.numberOfProcessors);
  for (final mib in [64, 128, 256]) {
    for (final ops in [1, 2, 3, 4]) {
      final native = await _measure(report, 'sodium $mib MiB t=$ops p=1', () => _sodium(mib, ops));
      if (ops == 2 || ops == 4) continue;
      final dart = await _measure(report, 'dart   $mib MiB t=$ops p=1', () => _dart(mib, ops, 1));
      report.check('both give the same key', base64.encode(native) == base64.encode(dart));
    }
    await _measure(report, 'dart   $mib MiB t=3 p=4', () => _dart(mib, 3, 4));
  }
  report.info('peak memory', '${ProcessInfo.maxRss ~/ (1024 * 1024)} MiB');
}

/// Candidates for the final setting: libsodium only, more passes.
Future<void> runArgonLongTask(Report report) async {
  for (final ops in [4, 5, 6, 8]) {
    await _measure(report, 'sodium 256 MiB t=$ops p=1', () => _sodium(256, ops));
  }
  report.info('peak memory', '${ProcessInfo.maxRss ~/ (1024 * 1024)} MiB');
}
