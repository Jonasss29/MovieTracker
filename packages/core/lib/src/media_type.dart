/// Kind of a media item (SPEC.md §2.1).
enum MediaType {
  movie('movie'),
  series('series');

  const MediaType(this.code);

  /// Value in the database and in exports. Never change it.
  final String code;
}
