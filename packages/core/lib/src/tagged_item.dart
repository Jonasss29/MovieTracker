import 'package:movietracker_core/src/media_item.dart';
import 'package:movietracker_core/src/media_type.dart';
import 'package:movietracker_core/src/tag.dart';
import 'package:movietracker_core/src/text_key.dart';

/// A media item with its [tags], the first one added comes first.
///
/// Deliberately has no [toString] of its own, so that no content ends up in an
/// error message.
class TaggedItem {
  TaggedItem(this.item, [this.tags = const []]);

  final MediaItem item;
  final List<Tag> tags;

  /// The title for comparing. Kept, because sorting needs it many times.
  late final titleKey = textKey(item.title);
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
