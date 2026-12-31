import 'dart:convert';
import 'dart:typed_data';

import 'package:movietracker_core/movietracker_core.dart';
import 'package:movietracker_core/src/encryption/bootstrap.dart';
import 'package:sodium/sodium_sumo.dart';
import 'package:test/test.dart';

import 'library_fixture.dart';

void main() {
  final databaseId = databaseIdOf(Uint8List.fromList(List.filled(16, 7)));
  final password = Password('correct horse');
  final recoveryKey = RecoveryKey.generate();
  late SecureKey key;
  late EncryptedBootstrap bootstrap;

  setUp(() {
    key = sodium.secureRandom(databaseKeyBytes);
    bootstrap = EncryptedBootstrap.create(
      key,
      databaseId: databaseId,
      protection: Protection(password, recoveryKey, cost: cheap),
    );
  });
  tearDown(() => key.dispose());

  Map<String, Object?> json() =>
      jsonDecode(utf8.decode(bootstrap.encode())) as Map<String, Object?>;

  /// As someone would do who changes the file on purpose.
  EncryptedBootstrap? forged(void Function(Map<String, Object?> json) change) {
    final content = json()..remove('checksum');
    change(content);
    content['checksum'] = base64Encode(
      sodium.crypto.genericHash(message: utf8.encode(jsonEncode(content))),
    );
    return Bootstrap.tryParse(utf8.encode(jsonEncode(content)))
        as EncryptedBootstrap?;
  }

  Map<String, Object?> slot(Map<String, Object?> json, String name) =>
      json[name]! as Map<String, Object?>;

  void expectUnlocks(EncryptedBootstrap bootstrap, Secret secret) {
    final unlocked = bootstrap.unlock(secret);
    expect(unlocked == key, isTrue);
    unlocked.dispose();
  }

  final isWrong = throwsA(isA<WrongSecretException>());

  test('opens with the password and with the recovery key', () {
    final read = Bootstrap.tryParse(bootstrap.encode())! as EncryptedBootstrap;

    expect(read.databaseId, databaseId);
    for (final secret in [password, recoveryKey]) {
      expectUnlocks(read, secret);
    }
    for (final secret in [
      Password('correct horse '),
      Password('Correct horse'),
      Password(recoveryKey.text),
      RecoveryKey.generate(),
    ]) {
      expect(() => read.unlock(secret), isWrong);
    }
  });

  test('contains nothing but what is needed to unlock', () {
    expect(json().keys, [
      'format',
      'encrypted',
      'database',
      'password',
      'recovery',
      'checksum',
    ]);
    expect(slot(json(), 'password').keys, [
      'algorithm',
      'memoryKiB',
      'passes',
      'salt',
      'nonce',
      'key',
    ]);
    expect(slot(json(), 'recovery').keys, ['nonce', 'key']);
    expect(
      (jsonDecode(
        utf8.decode(const PlainBootstrap().encode()),
      ) as Map<String, Object?>).keys,
      ['format', 'encrypted', 'checksum'],
    );
  });

  test('uses the settings of the security concept', () {
    final watch = Stopwatch()..start();
    bootstrap = EncryptedBootstrap.create(
      key,
      databaseId: databaseId,
      protection: Protection(password, recoveryKey),
    );

    // Much less would mean that the settings do not reach libsodium.
    expect(watch.elapsedMilliseconds, greaterThan(100));
    expect(slot(json(), 'password'), containsPair('algorithm', 'argon2id13'));
    expect(slot(json(), 'password'), containsPair('memoryKiB', 256 * 1024));
    expect(slot(json(), 'password'), containsPair('passes', 6));
    expectUnlocks(bootstrap, password);
  });

  test('never repeats salts and nonces', () {
    final first = json();
    bootstrap = bootstrap.withPassword(key, password, cheap);

    for (final name in ['salt', 'nonce', 'key']) {
      expect(
        slot(json(), 'password')[name],
        isNot(slot(first, 'password')[name]),
      );
    }
    expect(json()['recovery'], first['recovery']);
  });

  test('replaces the password or the recovery key alone', () {
    final newPassword = Password('new');
    final newRecoveryKey = RecoveryKey.generate();

    final first = bootstrap.withPassword(key, newPassword, cheap);
    expectUnlocks(first, newPassword);
    expectUnlocks(first, recoveryKey);
    expect(() => first.unlock(password), isWrong);

    final second = first.withRecoveryKey(key, newRecoveryKey);
    expectUnlocks(second, newPassword);
    expectUnlocks(second, newRecoveryKey);
    expect(() => second.unlock(recoveryKey), isWrong);
  });

  test('is damaged if anything in it has changed', () {
    final bytes = bootstrap.encode();

    for (var i = 0; i < bytes.length; i++) {
      // Spaces between the values do not matter.
      if (bytes[i] <= 0x20) continue;
      final damaged = Uint8List.fromList(bytes)..[i] ^= 1;
      Bootstrap? read;
      try {
        read = Bootstrap.tryParse(damaged);
      } on StorageException catch (error) {
        // The number of the format itself.
        expect(error.problem, StorageProblem.newerVersion);
        continue;
      }
      expect(read, isNull, reason: 'byte $i');
    }
    for (var length = 0; length < bytes.length - 2; length += 7) {
      expect(Bootstrap.tryParse(bytes.sublist(0, length)), isNull);
    }
    for (final content in ['null', '[]', '{}', '{"format": "1"}']) {
      expect(Bootstrap.tryParse(utf8.encode(content)), isNull, reason: content);
    }
  });

  test('does not open if someone has changed it on purpose', () {
    final other = databaseIdOf(Uint8List(16));

    expectUnlocks(forged((_) {})!, password);
    for (final change in <void Function(Map<String, Object?>)>[
      (json) => json['database'] = other,
      (json) => slot(json, 'password')['passes'] = 2,
      (json) => slot(json, 'password')['memoryKiB'] = 16,
      (json) => slot(json, 'password')['salt'] = base64Encode(Uint8List(16)),
      (json) => slot(json, 'password')['key'] = slot(json, 'recovery')['key'],
    ]) {
      expect(() => forged(change)!.unlock(password), isWrong);
    }
    expect(
      () => forged((json) => json['database'] = other)!.unlock(recoveryKey),
      isWrong,
    );
  });

  test('is refused with settings that no app has written', () {
    for (final change in <void Function(Map<String, Object?>)>[
      (json) => slot(json, 'password')['memoryKiB'] = 1 << 40,
      (json) => slot(json, 'password')['memoryKiB'] = 0,
      (json) => slot(json, 'password')['passes'] = 1 << 30,
      (json) => slot(json, 'password')['passes'] = 0,
      (json) => slot(json, 'password')['algorithm'] = 'argon2i13',
      (json) => slot(json, 'password')['salt'] = '',
      (json) => slot(json, 'recovery')['nonce'] = '',
      (json) => slot(json, 'recovery')['key'] = '',
      (json) => json.remove('recovery'),
    ]) {
      expect(forged(change), isNull);
    }
  });

  test('of a newer app is not taken for damaged', () {
    expect(
      () => forged((json) => json['format'] = 2),
      throwsA(
        isA<StorageException>().having(
          (e) => e.problem,
          'problem',
          StorageProblem.newerVersion,
        ),
      ),
    );
  });

  test('names the memory it needs if there is not enough', () {
    expect(
      () => bootstrap.withPassword(
        key,
        password,
        // 2 TiB
        const KdfCost(memoryKiB: 2 << 30, passes: 1),
      ),
      throwsA(
        isA<StorageException>()
            .having((e) => e.problem, 'problem', StorageProblem.notEnoughMemory)
            .having((e) => e.requiredMiB, 'memory', 2 << 20),
      ),
    );
  });
}
