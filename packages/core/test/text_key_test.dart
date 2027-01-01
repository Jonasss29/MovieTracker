import 'package:movietracker_core/src/text_key.dart';
import 'package:test/test.dart';

void main() {
  test('ignores case, umlauts and accents', () {
    for (final (text, key) in [
      ('Salt Border', 'salt border'),
      ('ÄÖÜ äöü', 'aou aou'),
      ('Straße', 'strasse'),
      ('STRAẞE', 'strasse'),
      ('Élan Ångström Øre', 'elan angstrom ore'),
      ('Œuvre', 'oeuvre'),
      ('İstanbul', 'istanbul'),
      // The accent as a character of its own.
      ('U\u0308ber', 'uber'),
    ]) {
      expect(textKey(text), key);
    }
  });

  test('keeps everything else', () {
    for (final text in ['', '映画 🎬', 'жизнь', '3 – 2 …']) {
      expect(textKey(text), text);
    }
  });
}
