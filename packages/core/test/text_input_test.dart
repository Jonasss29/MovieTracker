import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

import 'library_fixture.dart';

/// As the German app passes them on.
final _german = DateWords(
  months: const [
    ['Januar'],
    ['Februar'],
    ['März', 'Maerz', 'Marz', 'Mrz'],
    ['April'],
    ['Mai'],
    ['Juni'],
    ['Juli'],
    ['August'],
    ['September'],
    ['Oktober'],
    ['November'],
    ['Dezember'],
  ],
  today: 'heute',
  tomorrow: 'morgen',
);

void main() {
  Matcher refuses(
    ItemField field, [
    InvalidReason reason = InvalidReason.notUnderstood,
  ]) => throwsInvalid({field: reason});

  void understands<T>(T? Function(String text) parse, Map<String, T?> inputs) {
    for (final MapEntry(key: text, value: expected) in inputs.entries) {
      expect(parse(text), expected, reason: '"$text"');
    }
  }

  void refusesAll(
    Object? Function(String text) parse,
    ItemField field,
    List<String> inputs,
  ) {
    for (final text in inputs) {
      expect(() => parse(text), refuses(field), reason: '"$text"');
    }
  }

  test('position', () {
    understands(parsePosition, {
      '': null,
      '  ': null,
      '1:23:45': 5025,
      ' 0:47:00 ': 2820,
      '47:10': 2830,
      '0:05': 5,
      '1:5:00': 3900,
      '90:00': 5400,
      '125:30': 7530,
      '99:59:59': 359999,
    });
    refusesAll(parsePosition, ItemField.position, [
      '47',
      '1:75:00',
      '47:60',
      '47:5',
      '100:00:00',
      '-1:00',
      '1:23:45:00',
      'halb',
    ]);
  });

  test('rating', () {
    understands(parseRating, {
      '': null,
      '8': 80,
      '8,5': 85,
      '8.5': 85,
      ' 0 ': 0,
      '10': 100,
      '8,25': 83,
      '8,35': 84,
      '8,249': 82,
      '9,96': 100,
    });
    // Saving refuses it, as it does for any other number that is too large.
    expect(parseRating('11'), 110);
    refusesAll(parseRating, ItemField.rating, [
      'gut',
      '-1',
      '8,',
      ',5',
      '8/10',
      '100',
    ]);
  });

  test('year', () {
    understands(parseYear, {'': null, ' 1987 ': 1987});
    refusesAll(parseYear, ItemField.year, ['87', '19877', '1987a', '-1987']);
  });

  test('season and episode', () {
    understands((text) => parseNumber(ItemField.season, text), {
      '': null,
      ' 12 ': 12,
      '03': 3,
      '0': 0,
    });
    for (final field in [ItemField.season, ItemField.episode]) {
      refusesAll((text) => parseNumber(field, text), field, [
        '1.5',
        '-1',
        'zwei',
        '99999999999999999999',
      ]);
    }
  });

  group('year in a title', () {
    final today = Day(2026, 12, 29);

    test('is certain in brackets', () {
      expect(findYear('Salzgrenze (1987)', today), (
        title: 'Salzgrenze',
        year: 1987,
        isCertain: true,
      ));
      expect(findYear(' Salzgrenze(2036) ', today)?.year, 2036);
    });

    test('may belong to the title without them', () {
      expect(findYear('Salzgrenze 1987', today), (
        title: 'Salzgrenze',
        year: 1987,
        isCertain: false,
      ));
    });

    test('has to be one, and something has to be left', () {
      for (final title in [
        'Salzgrenze',
        'Salzgrenze (1066)',
        'Salzgrenze 2037',
        'Salzgrenze (87)',
        'Salzgrenze1987',
        '1987 Salzgrenze',
        '1987',
        '(1987)',
        '',
      ]) {
        expect(findYear(title, today), isNull, reason: title);
      }
    });
  });

  group('release date', () {
    ReleaseDate? parse(String text, {Day? today}) => parseReleaseDate(
      text,
      today: today ?? Day(2026, 12, 29),
      words: _german,
    );

    test('with a month', () {
      final march = ReleaseDate(2027, 3);
      understands(parse, {
        '': null,
        '3': march,
        'März': march,
        'mrz': march,
        'MAERZ': march,
        'mär': march,
        '3/27': march,
        '3.2027': march,
        '3 / 2027': march,
        '2027-03': march,
        '2027-3': march,
        'März 27': march,
        'März 2027': march,
        'mrz. 27': march,
        'Jun': ReleaseDate(2027, 6),
        'Jul': ReleaseDate(2027, 7),
      });
    });

    test('with a day', () {
      final day = ReleaseDate(2027, 3, 14);
      understands(parse, {
        '14.3.': day,
        '14.3': day,
        '14/3': day,
        '14. März': day,
        '14 märz': day,
        '14.3.27': day,
        '14. 3. 2027': day,
        '14 3 2027': day,
        '2027-03-14': day,
        '14. März 2027': day,
        '3/4': ReleaseDate(2027, 4, 3),
        'heute': ReleaseDate(2026, 12, 29),
        ' Morgen ': ReleaseDate(2026, 12, 30),
      });
    });

    test('without a year means the next possible one', () {
      understands(parse, {
        '12': ReleaseDate(2026, 12),
        '11': ReleaseDate(2027, 11),
        '29.12.': ReleaseDate(2026, 12, 29),
        '28.12.': ReleaseDate(2027, 12, 28),
        '29.2.': ReleaseDate(2028, 2, 29),
      });
      expect(parse('29.2.', today: Day(2096, 3, 1)), ReleaseDate(2104, 2, 29));
      expect(
        parse('morgen', today: Day(2026, 12, 31)),
        ReleaseDate(2027, 1, 1),
      );
    });

    test('needs a month', () {
      expect(
        () => parse(' 2027 '),
        refuses(ItemField.releaseDate, InvalidReason.monthMissing),
      );
    });

    test('has to exist', () {
      refusesAll(parse, ItemField.releaseDate, [
        '0',
        '13',
        '13/27',
        '32.3.',
        '30.2.',
        '29.2.27',
        '2027-13',
        '3/0',
        'ma',
        'ju',
        'Frühling',
        '14. Frühling',
        '14.3.27 abends',
        '14.3.2',
        '3/270',
        'bald',
      ]);
    });

    test('needs the names of all months', () {
      expect(
        () => DateWords(months: const [], today: 'today', tomorrow: 'tomorrow'),
        throwsArgumentError,
      );
    });
  });
}
