import 'package:movietracker_core/src/tagged_item.dart';

/// What the list can be sorted by (SPEC.md §3.3). Empty values always come
/// last, and the title decides between equal ones.
enum ItemSort {
  title,
  year,
  rating,
  lastWatched,
  updated,
  statusChanged,
  releaseDate;

  int compare(TaggedItem a, TaggedItem b) {
    final (first, second) = (a.item, b.item);
    final order = switch (this) {
      title => 0,
      year => _highestFirst(first.year, second.year),
      rating => _highestFirst(first.ratingTenths, second.ratingTenths),
      lastWatched => _highestFirst(first.lastWatchedOn, second.lastWatchedOn),
      updated => _highestFirst(first.updatedAt, second.updatedAt),
      statusChanged => _highestFirst(
        first.statusChangedAt,
        second.statusChangedAt,
      ),
      releaseDate => _emptyLast(
        first.releaseDate,
        second.releaseDate,
        (a, b) => a.compareTo(b),
      ),
    };
    if (order != 0) return order;
    final titles = a.titleKey.compareTo(b.titleKey);
    // Two equal titles must not change places from one time to the next.
    return titles != 0 ? titles : first.id.compareTo(second.id);
  }
}

int _highestFirst<T extends Comparable<Object?>>(T? a, T? b) =>
    _emptyLast(a, b, (a, b) => b.compareTo(a));

int _emptyLast<T>(T? a, T? b, int Function(T a, T b) compare) {
  if (a == null || b == null) return (a == null ? 1 : 0) - (b == null ? 1 : 0);
  return compare(a, b);
}

/// An order that stays the same while the entries change, so that no row moves
/// away from below the pointer (SPEC.md §3.3).
class FixedOrder {
  FixedOrder(Iterable<TaggedItem> entries, ItemSort sort)
    : _places = {
        for (final (index, entry) in ([...entries]..sort(sort.compare)).indexed)
          entry.item.id: index,
      };

  final Map<String, int> _places;

  /// Puts [entries] into this order. The ones it does not know yet come first
  /// and stay in the order they have.
  List<TaggedItem> arrange(Iterable<TaggedItem> entries) {
    final known = <(int, TaggedItem)>[];
    final added = <TaggedItem>[];
    for (final entry in entries) {
      final place = _places[entry.item.id];
      place == null ? added.add(entry) : known.add((place, entry));
    }
    known.sort((a, b) => a.$1.compareTo(b.$1));
    return [...added, for (final (_, entry) in known) entry];
  }
}
