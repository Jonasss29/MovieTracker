import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/item_rules.dart';
import 'package:movietracker_core/src/media_item.dart';
import 'package:movietracker_core/src/media_type.dart';
import 'package:movietracker_core/src/tag.dart';
import 'package:movietracker_core/src/text_key.dart';
import 'package:movietracker_core/src/viewing.dart';

/// A media item with everything that belongs to it.
///
/// Deliberately has no [toString] of its own, so that no content ends up in an
/// error message.
class TaggedItem {
  TaggedItem(this.item, {this.tags = const [], this.viewings = const []});

  final MediaItem item;

  /// The first one added comes first.
  final List<Tag> tags;

  /// Oldest first. The ones without a day come before all others.
  final List<Viewing> viewings;

  /// The title for comparing. Kept, because sorting needs it many times.
  late final titleKey = textKey(item.title);
}

/// The entry that a new one with this [title] and [year] would repeat
/// (SPEC.md §5). Another year makes it another title, but one of the two may
/// not be known. Case and accents do not matter.
TaggedItem? findSameTitle(
  Iterable<TaggedItem> entries,
  String title,
  int? year, {
  required Day today,
}) {
  final (cleaned, knownYear) = splitTitle(title, year, today);
  final key = textKey(cleaned);
  if (key.isEmpty) return null;
  final same = [
    for (final entry in entries)
      if (entry.titleKey == key) entry,
  ];
  TaggedItem? withYear(bool Function(int? year) fits) =>
      same.where((entry) => fits(entry.item.year)).firstOrNull;
  return withYear((year) => year == knownYear) ??
      withYear((year) => year == null || knownYear == null);
}

/// What the whole window is limited to (SPEC.md §3.1).
class ItemFilter {
  const ItemFilter({this.type, this.tag, this.onlyFavorites = false});

  /// Null for movies and series together.
  final MediaType? type;

  /// Null for all, also for those without a tag.
  final Tag? tag;
  final bool onlyFavorites;

  bool allows(TaggedItem entry) {
    final TaggedItem(:item, :tags) = entry;
    return (type == null || item.type == type) &&
        (!onlyFavorites || item.favorite) &&
        (tag == null || tags.any((other) => other.id == tag!.id));
  }

  /// Fields that may be empty take a function, see [MediaItem.copyWith].
  ItemFilter copyWith({
    MediaType? Function()? type,
    Tag? Function()? tag,
    bool? onlyFavorites,
  }) => ItemFilter(
    type: type == null ? this.type : type(),
    tag: tag == null ? this.tag : tag(),
    onlyFavorites: onlyFavorites ?? this.onlyFavorites,
  );
}

/// All tags that at least one of the [entries] has, from A to Z.
List<Tag> usedTags(Iterable<TaggedItem> entries) {
  final tags = {
    for (final entry in entries)
      for (final tag in entry.tags) tag.id: tag,
  };
  final keys = {
    for (final MapEntry(key: id, value: tag) in tags.entries)
      id: textKey(tag.name),
  };
  return [...tags.values]..sort((a, b) => keys[a.id]!.compareTo(keys[b.id]!));
}
