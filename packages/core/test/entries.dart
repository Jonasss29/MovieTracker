import 'package:movietracker_core/movietracker_core.dart';

/// A media item that has never been in a database. Its id is its [title].
TaggedItem entry(
  String title, {
  String? id,
  MediaType type = MediaType.movie,
  int? year,
  int? ratingTenths,
  bool favorite = false,
  Day? lastWatchedOn,
  ReleaseDate? releaseDate,
  DateTime? statusChangedAt,
  DateTime? updatedAt,
  List<Tag> tags = const [],
}) {
  final now = DateTime.utc(2026, 12, 29);
  return TaggedItem(
    MediaItem(
      id: id ?? title,
      type: type,
      title: title,
      status: MediaStatus.watchlist,
      year: year,
      ratingTenths: ratingTenths,
      favorite: favorite,
      lastWatchedOn: lastWatchedOn,
      releaseDate: releaseDate,
      statusChangedAt: statusChangedAt ?? now,
      createdAt: now,
      updatedAt: updatedAt ?? now,
    ),
    tags: tags,
  );
}

Tag tag(String name) {
  final now = DateTime.utc(2026, 12, 29);
  return Tag(id: 'id of $name', name: name, createdAt: now, updatedAt: now);
}

List<String> titles(Iterable<TaggedItem> entries) => [
  for (final entry in entries) entry.item.title,
];
