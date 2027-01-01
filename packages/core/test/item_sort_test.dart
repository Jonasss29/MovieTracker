import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

import 'entries.dart';

void main() {
  /// The titles of [entries] from first to last.
  List<String> sorted(ItemSort sort, List<TaggedItem> entries) =>
      titles([...entries]..sort(sort.compare));

  group('the order', () {
    test('of titles goes from A to Z, an umlaut is like its letter', () {
      expect(
        sorted(ItemSort.title, [
          for (final title in [
            'Zebra',
            'öl',
            'Ofen',
            'Über',
            'Apfel',
            'Ähre',
            'Umweg',
            '12',
          ])
            entry(title),
        ]),
        ['12', 'Ähre', 'Apfel', 'Ofen', 'öl', 'Über', 'Umweg', 'Zebra'],
      );
    });

    test('of release dates begins with the next one', () {
      expect(
        sorted(ItemSort.releaseDate, [
          entry('nothing known'),
          entry('March', releaseDate: ReleaseDate(2027, 3)),
          entry('next year', releaseDate: ReleaseDate(2028, 1)),
          entry('end of March', releaseDate: ReleaseDate(2027, 3, 31)),
          entry('April', releaseDate: ReleaseDate(2027, 4, 1)),
          entry('already out', releaseDate: ReleaseDate(2026, 12, 1)),
        ]),
        [
          'already out',
          'end of March',
          'March',
          'April',
          'next year',
          'nothing known',
        ],
      );
    });

    final early = DateTime.utc(2026, 5, 3, 8);
    final late = DateTime.utc(2026, 5, 3, 9);
    for (final MapEntry(key: sort, value: (high, low)) in {
      ItemSort.year: (entry('B', year: 2020), entry('A', year: 1950)),
      ItemSort.rating: (
        entry('B', ratingTenths: 85),
        // A real rating and not an empty one.
        entry('A', ratingTenths: 0),
      ),
      ItemSort.lastWatched: (
        entry('B', lastWatchedOn: Day(2026, 5, 3)),
        entry('A', lastWatchedOn: Day(2025, 12, 31)),
      ),
      ItemSort.updated: (
        entry('B', updatedAt: late),
        entry('A', updatedAt: early),
      ),
      ItemSort.statusChanged: (
        entry('B', statusChangedAt: late),
        entry('A', statusChangedAt: early),
      ),
    }.entries) {
      test('of ${sort.name} begins with the highest or newest', () {
        expect(sorted(sort, [low, high]), ['B', 'A']);
      });
    }

    for (final sort in ItemSort.values) {
      test('of ${sort.name} leaves equal and empty values to the title', () {
        expect(sorted(sort, [entry('C'), entry('a'), entry('B')]), [
          'a',
          'B',
          'C',
        ]);
      });
    }

    test('puts empty values last', () {
      for (final (sort, full) in [
        (ItemSort.year, entry('Z', year: 1900)),
        (ItemSort.rating, entry('Z', ratingTenths: 0)),
        (ItemSort.lastWatched, entry('Z', lastWatchedOn: Day(1990, 1, 1))),
        (ItemSort.releaseDate, entry('Z', releaseDate: ReleaseDate(2036, 1))),
      ]) {
        expect(sorted(sort, [entry('A'), full]), ['Z', 'A']);
      }
    });

    test('of equal titles is always the same', () {
      final first = entry('Same', id: '1');
      final second = entry('Same', id: '2');
      expect([second, first]..sort(ItemSort.title.compare), [first, second]);
    });
  });

  group('a fixed order', () {
    final entries = [entry('B'), entry('A'), entry('C')];

    test('does not follow changes', () {
      final order = FixedOrder(entries, ItemSort.title);

      expect(titles(order.arrange(entries)), ['A', 'B', 'C']);
      // The same media item with another title.
      final changed = [entries[0], entry('Z', id: 'A'), entries[2]];
      expect(titles(order.arrange(changed)), ['Z', 'B', 'C']);
    });

    test('keeps the place of an entry that is gone for a while', () {
      final order = FixedOrder(entries, ItemSort.title);

      expect(titles(order.arrange([entries[2], entries[1]])), ['A', 'C']);
      expect(titles(order.arrange(entries)), ['A', 'B', 'C']);
    });

    test('puts new entries first', () {
      final order = FixedOrder(entries, ItemSort.title);

      expect(titles(order.arrange([entry('Y'), ...entries, entry('X')])), [
        'Y',
        'X',
        'A',
        'B',
        'C',
      ]);
    });
  });
}
