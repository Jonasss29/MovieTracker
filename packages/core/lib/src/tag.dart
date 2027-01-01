/// A name that groups media items (SPEC.md §2.4).
///
/// Deliberately has no [toString] of its own, so that no content ends up in an
/// error message.
class Tag {
  const Tag({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  Tag deleted(DateTime now) => Tag(
    id: id,
    name: name,
    createdAt: createdAt,
    updatedAt: now,
    deletedAt: now,
  );
}
