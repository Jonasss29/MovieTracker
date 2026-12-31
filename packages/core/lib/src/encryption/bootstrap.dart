import 'dart:convert';
import 'dart:typed_data';

import 'package:movietracker_core/src/encryption/secret.dart';
import 'package:movietracker_core/src/storage_exception.dart';
import 'package:sodium/sodium_sumo.dart';

/// Every isolate that needs it loads its own access to libsodium. That only
/// takes time in browsers, which is why the type has to be stated.
final sodium = SodiumSumoInit.init() as SodiumSumo;

/// How expensive it is to try a password (SECURITY-CONCEPT.md §4.8).
class KdfCost {
  const KdfCost({required this.memoryKiB, required this.passes});

  /// Measured in phase 1: 0.6 to 0.8 seconds.
  static const standard = KdfCost(memoryKiB: 256 * 1024, passes: 6);

  final int memoryKiB;
  final int passes;
}

/// What the user chooses when the data gets encrypted.
class Protection {
  const Protection(
    this.password,
    this.recoveryKey, {
    this.cost = KdfCost.standard,
  });

  final Password password;
  final RecoveryKey recoveryKey;

  /// Only tests use less.
  final KdfCost cost;
}

/// The content of `bootstrap.json`: whether the database is encrypted and what
/// is needed to unlock it (SECURITY-CONCEPT.md §4.1).
sealed class Bootstrap {
  const Bootstrap();

  /// Null if [bytes] are damaged. Throws a [StorageException] if a newer
  /// version of the app has written them.
  static Bootstrap? tryParse(Uint8List bytes) {
    try {
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      if (json['format'] as int > _format) {
        throw const StorageException(StorageProblem.newerVersion);
      }
      if (json.remove('checksum') != _checksum(json)) return null;
      return json['encrypted'] as bool
          ? EncryptedBootstrap._fromJson(json)
          : const PlainBootstrap();
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  static const _format = 1;

  /// The first 16 bytes of the database this belongs to, see [databaseIdOf].
  String get databaseId;

  Map<String, Object?> _toJson();

  Uint8List encode() {
    final json = _toJson();
    json['checksum'] = _checksum(json);
    return utf8.encode('${const JsonEncoder.withIndent('  ').convert(json)}\n');
  }

  /// Tells a damaged file from a wrong password. It is no protection against
  /// changes on purpose, those make the keys unusable instead.
  static String _checksum(Map<String, Object?> json) => base64Encode(
    sodium.crypto.genericHash(message: utf8.encode(jsonEncode(json))),
  );
}

/// The start of every database that is not encrypted, "SQLite format 3".
final plainDatabaseId = databaseIdOf(
  Uint8List.fromList([...ascii.encode('SQLite format 3'), 0]),
);

/// Names a database by its first 16 bytes. If it is encrypted, they are random.
/// They stay the same for its whole life, but not if it is encrypted again.
String databaseIdOf(Uint8List start) => base64Encode(start);

final class PlainBootstrap extends Bootstrap {
  const PlainBootstrap();

  @override
  String get databaseId => plainDatabaseId;

  @override
  Map<String, Object?> _toJson() => {
    'format': Bootstrap._format,
    'encrypted': false,
  };
}

/// Contains the key of the database twice, wrapped with the password and with
/// the recovery key.
final class EncryptedBootstrap extends Bootstrap {
  const EncryptedBootstrap._({
    required this.databaseId,
    required this._password,
    required this._recovery,
  });

  factory EncryptedBootstrap.create(
    SecureKey key, {
    required String databaseId,
    required Protection protection,
  }) => EncryptedBootstrap._(
    databaseId: databaseId,
    password: _PasswordSlot.wrap(
      key,
      databaseId,
      protection.password,
      protection.cost,
    ),
    recovery: _RecoverySlot.wrap(key, databaseId, protection.recoveryKey),
  );

  factory EncryptedBootstrap._fromJson(
    Map<String, Object?> json,
  ) => EncryptedBootstrap._(
    databaseId: json['database'] as String,
    password: _PasswordSlot.fromJson(json['password'] as Map<String, Object?>),
    recovery: _RecoverySlot.fromJson(json['recovery'] as Map<String, Object?>),
  );

  @override
  final String databaseId;
  final _PasswordSlot _password;
  final _RecoverySlot _recovery;

  /// Returns the key of the database, which the caller has to dispose. Throws a
  /// [WrongSecretException] if [secret] does not fit.
  SecureKey unlock(Secret secret) => switch (secret) {
    Password() => _password.unwrap(databaseId, secret),
    RecoveryKey() => _recovery.unwrap(databaseId, secret),
  };

  /// [key] is the one that [unlock] has returned.
  EncryptedBootstrap withPassword(
    SecureKey key,
    Password password,
    KdfCost cost,
  ) => EncryptedBootstrap._(
    databaseId: databaseId,
    password: _PasswordSlot.wrap(key, databaseId, password, cost),
    recovery: _recovery,
  );

  /// [key] is the one that [unlock] has returned.
  EncryptedBootstrap withRecoveryKey(SecureKey key, RecoveryKey recoveryKey) =>
      EncryptedBootstrap._(
        databaseId: databaseId,
        password: _password,
        recovery: _RecoverySlot.wrap(key, databaseId, recoveryKey),
      );

  @override
  Map<String, Object?> _toJson() => {
    'format': Bootstrap._format,
    'encrypted': true,
    'database': databaseId,
    'password': _password.toJson(),
    'recovery': _recovery.toJson(),
  };
}

class _PasswordSlot {
  const _PasswordSlot(this._cost, this._salt, this._key);

  factory _PasswordSlot.wrap(
    SecureKey key,
    String databaseId,
    Password password,
    KdfCost cost,
  ) {
    final salt = sodium.randombytes.buf(sodium.crypto.pwhash.saltBytes);
    final passwordKey = _derive(password, salt, cost);
    try {
      return _PasswordSlot(
        cost,
        salt,
        _WrappedKey.wrap(key, passwordKey, _context(databaseId, cost, salt)),
      );
    } finally {
      passwordKey.dispose();
    }
  }

  factory _PasswordSlot.fromJson(Map<String, Object?> json) {
    final cost = KdfCost(
      memoryKiB: json['memoryKiB'] as int,
      passes: json['passes'] as int,
    );
    final salt = base64Decode(json['salt'] as String);
    if (json['algorithm'] != _algorithm ||
        salt.length != sodium.crypto.pwhash.saltBytes ||
        // More than any version of the app would choose. Trying it could make
        // the computer unusable.
        cost.memoryKiB < 8 ||
        cost.memoryKiB > 4 * 1024 * 1024 ||
        cost.passes < 1 ||
        cost.passes > 100) {
      throw const FormatException();
    }
    return _PasswordSlot(cost, salt, _WrappedKey.fromJson(json));
  }

  static const _algorithm = 'argon2id13';

  final KdfCost _cost;
  final Uint8List _salt;
  final _WrappedKey _key;

  SecureKey unwrap(String databaseId, Password password) {
    final passwordKey = _derive(password, _salt, _cost);
    try {
      return _key.unwrap(passwordKey, _context(databaseId, _cost, _salt));
    } finally {
      passwordKey.dispose();
    }
  }

  Map<String, Object?> toJson() => {
    'algorithm': _algorithm,
    'memoryKiB': _cost.memoryKiB,
    'passes': _cost.passes,
    'salt': base64Encode(_salt),
    ..._key.toJson(),
  };

  static List<Object> _context(
    String databaseId,
    KdfCost cost,
    Uint8List salt,
  ) => [
    'password',
    Bootstrap._format,
    databaseId,
    _algorithm,
    cost.memoryKiB,
    cost.passes,
    base64Encode(salt),
  ];

  static SecureKey _derive(Password password, Uint8List salt, KdfCost cost) {
    final text = utf8.encode(password.text);
    try {
      return sodium.crypto.pwhash.callRaw(
        outLen: _WrappedKey.keyBytes,
        password: Int8List.sublistView(text),
        salt: salt,
        opsLimit: cost.passes,
        memLimit: cost.memoryKiB * 1024,
        alg: CryptoPwhashAlgorithm.argon2id13,
      );
    } on SodiumException {
      // The only reason for it to fail with valid settings.
      throw StorageException(
        StorageProblem.notEnoughMemory,
        requiredMiB: (cost.memoryKiB / 1024).ceil(),
      );
    } finally {
      text.fillRange(0, text.length, 0);
    }
  }
}

class _RecoverySlot {
  const _RecoverySlot(this._key);

  factory _RecoverySlot.wrap(
    SecureKey key,
    String databaseId,
    RecoveryKey recoveryKey,
  ) {
    final wrappingKey = _derive(recoveryKey);
    try {
      return _RecoverySlot(
        _WrappedKey.wrap(key, wrappingKey, _context(databaseId)),
      );
    } finally {
      wrappingKey.dispose();
    }
  }

  factory _RecoverySlot.fromJson(Map<String, Object?> json) =>
      _RecoverySlot(_WrappedKey.fromJson(json));

  final _WrappedKey _key;

  SecureKey unwrap(String databaseId, RecoveryKey recoveryKey) {
    final wrappingKey = _derive(recoveryKey);
    try {
      return _key.unwrap(wrappingKey, _context(databaseId));
    } finally {
      wrappingKey.dispose();
    }
  }

  Map<String, Object?> toJson() => _key.toJson();

  static List<Object> _context(String databaseId) => [
    'recovery',
    Bootstrap._format,
    databaseId,
  ];

  /// Only brings it to the right length. It is random, so there is no need to
  /// make trying expensive.
  static SecureKey _derive(RecoveryKey recoveryKey) {
    final bytes = sodium.secureCopy(recoveryKey.bytes);
    final hash = sodium.crypto.genericHash(
      message: utf8.encode('MovieTracker recovery key'),
      outLen: _WrappedKey.keyBytes,
      key: bytes,
    );
    bytes.dispose();
    return _moveToSecureKey(hash);
  }
}

/// The key of a database, encrypted with another key.
class _WrappedKey {
  const _WrappedKey(this._nonce, this._cipherText);

  /// [context] is not secret, but has to be the same for [unwrap].
  factory _WrappedKey.wrap(
    SecureKey key,
    SecureKey wrappingKey,
    List<Object> context,
  ) {
    final nonce = sodium.randombytes.buf(_aead.nonceBytes);
    return _WrappedKey(
      nonce,
      key.runUnlockedSync(
        (bytes) => _aead.encrypt(
          message: bytes,
          nonce: nonce,
          key: wrappingKey,
          additionalData: utf8.encode(jsonEncode(context)),
        ),
      ),
    );
  }

  factory _WrappedKey.fromJson(Map<String, Object?> json) {
    final nonce = base64Decode(json['nonce'] as String);
    final cipherText = base64Decode(json['key'] as String);
    if (nonce.length != _aead.nonceBytes ||
        cipherText.length != databaseKeyBytes + _aead.aBytes) {
      throw const FormatException();
    }
    return _WrappedKey(nonce, cipherText);
  }

  static final _aead = sodium.crypto.aeadXChaCha20Poly1305IETF;

  static final keyBytes = _aead.keyBytes;

  final Uint8List _nonce;
  final Uint8List _cipherText;

  SecureKey unwrap(SecureKey wrappingKey, List<Object> context) {
    try {
      return _moveToSecureKey(
        _aead.decrypt(
          cipherText: _cipherText,
          nonce: _nonce,
          key: wrappingKey,
          additionalData: utf8.encode(jsonEncode(context)),
        ),
      );
    } on SodiumException {
      throw const WrongSecretException();
    }
  }

  Map<String, Object?> toJson() => {
    'nonce': base64Encode(_nonce),
    'key': base64Encode(_cipherText),
  };
}

const databaseKeyBytes = 32;

/// Also clears [bytes].
SecureKey _moveToSecureKey(Uint8List bytes) {
  final key = sodium.secureCopy(bytes);
  bytes.fillRange(0, bytes.length, 0);
  return key;
}
