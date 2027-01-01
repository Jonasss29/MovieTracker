import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

import 'library_fixture.dart';

/// As the German app passes them on.
final _german = DateWords(
  months: const [
    ['Januar', 'Jänner'],
    ['Februar', 'Feber'],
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
  days: const {
    'vorgestern': -2,
    'gestern': -1,
    'heute': 0,
    'morgen': 1,
    'übermorgen': 2,
  },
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
    List<String> inputs, [
    InvalidReason reason = InvalidReason.notUnderstood,
  ]) {
    for (final text in inputs) {
      expect(() => parse(text), refuses(field, reason), reason: '"$text"');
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
        '3 27': march,
        '2027-03': march,
        '2027-3': march,
        '2027/03': march,
        '2027.3': march,
        '2027 3': march,
        'März 27': march,
        'März 2027': march,
        'mrz. 27': march,
        '0327': march,
        '032027': march,
        'Jän 27': ReleaseDate(2027, 1),
        'Feber': ReleaseDate(2027, 2),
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
        '14 3': day,
        '1403': day,
        '140327': day,
        '14032027': day,
        '2027-03-14': day,
        '2027/03/14': day,
        '2027.3.14': day,
        '2027 03 14': day,
        '14. März 2027': day,
        '3/4': ReleaseDate(2027, 4, 3),
        'heute': ReleaseDate(2026, 12, 29),
        ' Morgen ': ReleaseDate(2026, 12, 30),
        'übermorgen': ReleaseDate(2026, 12, 31),
        'gestern': ReleaseDate(2026, 12, 28),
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

    test('with two digits for a year that is too far away was before', () {
      understands(parse, {
        '3/36': ReleaseDate(2036, 3),
        '3/37': ReleaseDate(1937, 3),
        '0337': ReleaseDate(1937, 3),
        'März 99': ReleaseDate(1999, 3),
        '140399': ReleaseDate(1999, 3, 14),
        '29.2.96': ReleaseDate(1996, 2, 29),
        // Saving refuses it, because all digits are there.
        '3/2037': ReleaseDate(2037, 3),
      });
      expect(parse('3/37', today: Day(2027, 1, 1)), ReleaseDate(2037, 3));
      refusesAll(parse, ItemField.releaseDate, [
        '29.2.99',
      ], InvalidReason.noSuchDay);
    });

    test('needs a month', () {
      expect(
        () => parse(' 2027 '),
        refuses(ItemField.releaseDate, InvalidReason.monthMissing),
      );
      // Too early or too late to be a year.
      refusesAll(parse, ItemField.releaseDate, ['1427', '1879', '2037']);
      // Looks like a year, but there is such a day.
      expect(parse('2012'), ReleaseDate(2027, 12, 20));
    });

    test('has to exist', () {
      refusesAll(parse, ItemField.releaseDate, [
        '32.3.',
        '30.2.',
        '3002',
        '31. April',
        '31.4.28',
        '29.2.27',
        '2027-02-29',
        '3202',
        '300227',
      ], InvalidReason.noSuchDay);
    });

    test('has to be one', () {
      refusesAll(parse, ItemField.releaseDate, [
        '0',
        '13',
        '13/27',
        '2027-13',
        'ma',
        'ju',
        'Frühling',
        '14. Frühling',
        '14.3.27 abends',
        '14.3.2',
        '3/270',
        'bald',
        // Could be two different days.
        '312',
        '14327',
        '1403202',
      ]);
    });

    test('needs the names of all months', () {
      expect(
        () => DateWords(months: const [], days: const {}),
        throwsArgumentError,
      );
    });
  });

  group('day that has been', () {
    const field = ItemField.completedOn;
    Day? parse(String text, {Day? today}) => parseDay(
      field,
      text,
      today: today ?? Day(2026, 12, 29),
      words: _german,
    );

    test('with a year', () {
      final day = Day(2026, 11, 28);
      understands(parse, {
        '': null,
        '28.11.26': day,
        '28. 11. 2026': day,
        '28 11 26': day,
        '28 11 2026': day,
        '28/11/26': day,
        '281126': day,
        '28112026': day,
        '2026-11-28': day,
        '2026 11 28': day,
        '28. November 2026': day,
        '28.12.99': Day(1999, 12, 28),
        '281299': Day(1999, 12, 28),
        // Saving refuses them, because they are in the future.
        '30.12.26': Day(2026, 12, 30),
        '28.12.27': Day(2027, 12, 28),
      });
    });

    test('without a year has been within the last twelve months', () {
      understands(parse, {
        '29.12.': Day(2026, 12, 29),
        '28 12': Day(2026, 12, 28),
        '2812': Day(2026, 12, 28),
        '28. dez': Day(2026, 12, 28),
        '30.12.': Day(2025, 12, 30),
        '3012': Day(2025, 12, 30),
        ' Heute ': Day(2026, 12, 29),
        'gestern': Day(2026, 12, 28),
        'vorgestern': Day(2026, 12, 27),
        // Saving refuses it as well.
        'morgen': Day(2026, 12, 30),
      });
      expect(parse('gestern', today: Day(2027, 1, 1)), Day(2026, 12, 31));
      expect(parse('0101', today: Day(2027, 1, 1)), Day(2027, 1, 1));
      expect(parse('0201', today: Day(2027, 1, 1)), Day(2026, 1, 2));
      expect(parse('29.2.', today: Day(2025, 2, 28)), Day(2024, 2, 29));
      // Two years ago, so it is not clear which one is meant.
      expect(() => parse('29.2.'), refuses(field));
      expect(() => parse('2902'), refuses(field));
      expect(parse('29.2.24'), Day(2024, 2, 29));
    });

    test('has to exist', () {
      refusesAll(parse, field, [
        '30.2.',
        '31.4.26',
        '29.2.25',
        '2026-02-30',
      ], InvalidReason.noSuchDay);
    });

    test('needs a day and a month', () {
      refusesAll(parse, field, [
        '12',
        '12/26',
        'Dezember',
        'Dezember 2026',
        '2026',
        '2026-12',
        '1226',
        '122026',
        '312',
        'neulich',
      ]);
    });
  });
}
