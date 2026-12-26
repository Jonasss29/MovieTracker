import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' as dart_crypto;
import 'package:sodium/sodium_sumo.dart';
import 'package:sqlite3/sqlite3.dart' as raw;

import 'report.dart';

/// The prebuilt SQLCipher does not export sqlite3_key. Calling sqlite3_exec
/// ourselves lets the key stay in native memory instead of a Dart string.
@Native<Int Function(Pointer<Void>, Pointer<Uint8>, Pointer<Void>, Pointer<Void>, Pointer<Void>)>(
  symbol: 'sqlite3_exec',
  assetId: 'package:sqlite3/src/ffi/libsqlite3.g.dart',
  isLeaf: true,
)
external int _exec(
  Pointer<Void> db,
  Pointer<Uint8> sql,
  Pointer<Void> callback,
  Pointer<Void> context,
  Pointer<Void> error,
);

/// Builds `PRAGMA key = "x'..'"` inside locked libsodium memory and runs it.
int applySecureKey(SodiumSumo sodium, raw.Database db, SecureKey key) {
  const hex = [48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 97, 98, 99, 100, 101, 102];
  final prefix = Uint8List.fromList('PRAGMA key = "x\''.codeUnits);
  final suffix = Uint8List.fromList('\'";\u0000'.codeUnits);
  final sql = sodium.secureAlloc(prefix.length + key.length * 2 + suffix.length);
  try {
    return sql.runUnlockedSync(writable: true, (out) {
      out.setAll(0, prefix);
      key.runUnlockedSync((bytes) {
        for (var i = 0; i < bytes.length; i++) {
          out[prefix.length + 2 * i] = hex[bytes[i] >> 4];
          out[prefix.length + 2 * i + 1] = hex[bytes[i] & 15];
        }
      });
      out.setAll(prefix.length + key.length * 2, suffix);
      return _exec(db.handle.cast(), out.address, nullptr, nullptr, nullptr);
    });
  } finally {
    sql.dispose();
  }
}

Future<void> runKeysTask(Directory dir, Report report) async {
  final sodium = await SodiumSumoInit.init();
  report.info('libsodium', sodium.version);

  final aead = sodium.crypto.aeadXChaCha20Poly1305IETF;
  final kek = sodium.secureRandom(aead.keyBytes);
  final dek = sodium.secureRandom(32);
  final nonce = sodium.randombytes.buf(aead.nonceBytes);
  final aad = Uint8List.fromList('argon2id;m=262144;t=3;p=1'.codeUnits);

  final watch = Stopwatch()..start();
  final wrapped = dek.runUnlockedSync(
    (bytes) => aead.encrypt(message: bytes, nonce: nonce, key: kek, additionalData: aad),
  );
  final unwrapped = aead.decrypt(cipherText: wrapped, nonce: nonce, key: kek, additionalData: aad);
  report.info('XChaCha20-Poly1305 wrap + unwrap', '${watch.elapsedMicroseconds} us');
  report.check('unwrapped key equals original', _same(unwrapped, dek.extractBytes()));
  bool rejects(Uint8List cipher, SecureKey key, Uint8List data) {
    try {
      aead.decrypt(cipherText: cipher, nonce: nonce, key: key, additionalData: data);
      return false;
    } on SodiumException {
      return true;
    }
  }

  final tampered = Uint8List.fromList(wrapped)..[5] ^= 1;
  final otherParams = Uint8List.fromList('argon2id;m=8192;t=1;p=1'.codeUnits);
  report.check('wrong key is rejected', rejects(wrapped, sodium.secureRandom(32), aad));
  report.check('tampered data is rejected', rejects(tampered, kek, aad));
  report.check('changed KDF parameters are rejected', rejects(wrapped, kek, otherParams));

  final gcm = dart_crypto.AesGcm.with256bits();
  final gcmWatch = Stopwatch()..start();
  final box = await gcm.encrypt(
    dek.extractBytes(),
    secretKey: dart_crypto.SecretKey(kek.extractBytes()),
    aad: aad,
  );
  final gcmPlain = await gcm.decrypt(
    box,
    secretKey: dart_crypto.SecretKey(kek.extractBytes()),
    aad: aad,
  );
  report.info('AES-256-GCM (Dart) wrap + unwrap', '${gcmWatch.elapsedMicroseconds} us');
  report.check('AES-GCM roundtrip', _same(gcmPlain, dek.extractBytes()));

  final file = File('${dir.path}/keys.db');
  if (file.existsSync()) file.deleteSync();
  final db = raw.sqlite3.open(file.path);
  report.check('key from native memory is accepted', applySecureKey(sodium, db, dek) == 0);
  db.execute('CREATE TABLE t (x TEXT); INSERT INTO t VALUES (\'native\')');
  db.close();
  report.check(
    'file is encrypted',
    !String.fromCharCodes(file.readAsBytesSync()).startsWith('SQLite format 3'),
  );
  final hexKey = dek.extractBytes().map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  final again = raw.sqlite3.open(file.path)..execute("PRAGMA key = \"x'$hexKey'\"");
  report.check(
    'same key as text opens it',
    again.select('SELECT x FROM t').single['x'] == 'native',
  );
  again.close();
}

bool _same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
