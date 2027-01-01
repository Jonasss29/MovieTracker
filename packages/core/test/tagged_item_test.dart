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
