import 'dart:math';
import 'dart:typed_data';

/// Opens encrypted data.
sealed class Secret {
  const Secret();
}

/// Used exactly as it was typed, everything except an empty one is allowed
/// (SPEC.md §10.1).
final class Password extends Secret {
  Password(this.text) {
    if (text.isEmpty) throw ArgumentError('The password is empty');
  }

  final String text;
}

/// A random key to write down, for users who forget their password.
///
/// It has 128 bits and 12 more to check them, in 28 characters. The check
/// finds every single wrong character and every two that are swapped.
final class RecoveryKey extends Secret {
  RecoveryKey._(this.bytes);

  factory RecoveryKey.generate() {
    final random = Random.secure();
    return RecoveryKey._(
      Uint8List.fromList([
        for (var i = 0; i < _keyBits ~/ 8; i++) random.nextInt(256),
      ]),
    );
  }

  /// Null if [input] is not such a key, for example because of a typing error.
  /// Case, spaces and separators do not matter (SPEC.md §10.3).
  static RecoveryKey? tryParse(String input) {
    final text = input
        .toUpperCase()
        .replaceAll(RegExp(r'[\s\p{P}]', unicode: true), '')
        .replaceAll(RegExp('[IL]'), '1')
        .replaceAll('O', '0');
    final values = [
      for (final char in text.split('')) _characters.indexOf(char),
    ];
    if (values.length != _length || values.contains(-1)) return null;
    final bits = _toBits(values, 5);
    final key = bits.sublist(0, _keyBits);
    if (_fromBits(bits.sublist(_keyBits), _checkBits).single != _check(key)) {
      return null;
    }
    return RecoveryKey._(Uint8List.fromList(_fromBits(key, 8)));
  }

  static const _keyBits = 128;
  static const _checkBits = 12;
  static const _length = (_keyBits + _checkBits) ~/ 5;

  /// Without I, L, O and U, which are easy to mix up (Crockford's Base32).
  static const _characters = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  final Uint8List bytes;

  /// What the user writes down, in groups of four characters.
  String get text {
    final key = _toBits(bytes, 8);
    final characters = _fromBits([
      ...key,
      ..._toBits([_check(key)], _checkBits),
    ], 5).map((value) => _characters[value]).join();
    return [for (var i = 0; i < _length; i += 4) characters.substring(i, i + 4)]
        .join('-');
  }

  static List<int> _toBits(List<int> values, int width) => [
    for (final value in values)
      for (var i = width - 1; i >= 0; i--) value >> i & 1,
  ];

  static List<int> _fromBits(List<int> bits, int width) => [
    for (var i = 0; i < bits.length; i += width)
      bits.sublist(i, i + width).fold(0, (value, bit) => value << 1 | bit),
  ];

  /// CRC-12 with the polynomial 0x80f. It finds every error that stays within
  /// 12 bits, which are more than two characters.
  static int _check(List<int> bits) => bits.fold(
    0xfff,
    (crc, bit) => (crc << 1 ^ (crc >> 11 == bit ? 0 : 0x80f)) & 0xfff,
  );
}

/// Neither the password nor the recovery key fits.
class WrongSecretException implements Exception {
  const WrongSecretException();
}
