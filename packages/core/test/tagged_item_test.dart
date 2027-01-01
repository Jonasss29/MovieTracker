import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

import 'entries.dart';

void main() {
  final crime = tag('Krimi');
  final short = tag('Kurz');
  final entries = [
    entry('movie', tags: [crime]),
    entry('series', type: MediaType.series, tags: [short, crime]),
    entry('favorite', favorite: true, tags: [short]),
    entry('favorite series', type: MediaType.series, favorite: true),
  ];

  test('a filter lets through what fits to all of its parts', () {
    for (final (filter, expected) in [
      (const ItemFilter(), titles(entries)),
      (const ItemFilter(type: MediaType.movie), ['movie', 'favorite']),
      (ItemFilter(tag: crime), ['movie', 'series']),
      (const ItemFilter(onlyFavorites: true), ['favorite', 'favorite series']),
      (ItemFilter(type: MediaType.series, tag: crime), ['series']),
      (ItemFilter(tag: crime, onlyFavorites: true), <String>[]),
    ]) {
      expect(titles(entries.where(filter.allows)), expected);
    }
  });

  test('a filter can be changed in parts', () {
    final filter = ItemFilter(type: MediaType.series, tag: crime);

    final changed = filter.copyWith(tag: () => null, onlyFavorites: true);

    expect(titles(entries.where(changed.allows)), ['favorite series']);
  });

  group('the same title', () {
    final entries = [
      entry('Salzgrenze', id: 'without a year'),
      entry('Salzgrenze', id: 'of 1987', year: 1987),
      entry('Märchen', id: 'only with a year', year: 2003),
    ];
    String? find(String title, [int? year]) =>
        findSameTitle(entries, title, year, today: Day(2026, 12, 29))?.item.id;

    test('has the same year, or one of them is not known', () {
      expect(find('Salzgrenze', 1987), 'of 1987');
      expect(find('Salzgrenze'), 'without a year');
      expect(find('Salzgrenze', 2020), 'without a year');
      expect(find('Märchen'), 'only with a year');
      expect(find('Märchen', 2003), 'only with a year');
      expect(find('Märchen', 2004), isNull);
    });

    test('can bring its year along', () {
      expect(find('Salzgrenze (1987)'), 'of 1987');
      expect(find('Märchen (2004)'), isNull);
      // May belong to the title.
      expect(find('Märchen 2003'), isNull);
    });

    test('ignores case, accents and spaces, but is the whole one', () {
      expect(find('  MARCHEN '), 'only with a year');
      expect(find('Märch'), isNull);
      expect(find(' '), isNull);
    });
  });

  test('the used tags are there once and go from A to Z', () {
    final tags = usedTags([
      ...entries,
      entry('other', tags: [tag('älter'), tag('Zu zweit'), tag('Abend')]),
    ]);

    expect(
      [for (final tag in tags) tag.name],
      ['Abend', 'älter', 'Krimi', 'Kurz', 'Zu zweit'],
    );
  });
}
