import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

void main() {
  const characters = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  test('a password can be anything but empty', () {
    expect(() => Password(''), throwsArgumentError);
    expect(Password(' ').text, ' ');
  });

  group('a recovery key', () {
    test('has 28 characters in groups of four', () {
      final keys = {for (var i = 0; i < 50; i++) RecoveryKey.generate().text};

      expect(keys, hasLength(50));
      expect(
        keys,
        everyElement(
          matches(RegExp('^[$characters]{4}(-[$characters]{4}){6}\$')),
        ),
      );
    });

    test('is read as it was written', () {
      for (var i = 0; i < 50; i++) {
        final key = RecoveryKey.generate();
        final read = RecoveryKey.tryParse(key.text)!;

        expect(read.bytes, key.bytes);
        expect(read.bytes, hasLength(16));
        expect(read.text, key.text);
      }
    });

    test('is read in any spelling', () {
      // Has a 0 and a 1, which are easy to mix up.
      final key = Iterable.generate(
        1000,
        (_) => RecoveryKey.generate(),
      ).firstWhere((key) => key.text.contains('0') && key.text.contains('1'));
      final text = key.text;

      for (final spelling in [
        text.toLowerCase(),
        text.replaceAll('-', ''),
        ' ${text.replaceAll('-', ' – ')}\n',
        text.replaceAll('0', 'O').replaceAll('1', 'I'),
        text.replaceAll('0', 'o').replaceAll('1', 'l'),
      ]) {
        expect(RecoveryKey.tryParse(spelling)?.bytes, key.bytes);
      }
    });

    test('with a wrong character is refused', () {
      final text = RecoveryKey.generate().text;

      for (var i = 0; i < text.length; i++) {
        if (text[i] == '-') continue;
        for (final other in characters.split('')) {
          if (other == text[i]) continue;
          expect(
            RecoveryKey.tryParse(text.replaceRange(i, i + 1, other)),
            isNull,
          );
        }
      }
    });

    test('with two swapped characters is refused', () {
      final text = RecoveryKey.generate().text.replaceAll('-', '');

      for (var i = 0; i + 1 < text.length; i++) {
        if (text[i] == text[i + 1]) continue;
        final swapped = text.replaceRange(i, i + 2, text[i + 1] + text[i]);
        expect(RecoveryKey.tryParse(swapped), isNull);
      }
    });

    test('is refused if it is something else', () {
      final text = RecoveryKey.generate().text;

      for (final input in [
        '',
        '-',
        text.substring(1),
        '${text}0',
        text.replaceRange(0, 1, 'U'),
        text.replaceRange(0, 1, 'ä'),
        '0' * 28,
      ]) {
        expect(RecoveryKey.tryParse(input), isNull, reason: input);
      }
    });
  });
}
