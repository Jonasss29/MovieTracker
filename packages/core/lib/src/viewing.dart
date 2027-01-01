import 'package:movietracker_core/src/dates.dart';

/// One time a movie or series was watched to the end (SPEC.md §2.3).
class Viewing {
  const Viewing({
    required this.id,
    required this.mediaId,
    required this.createdAt,
    required this.updatedAt,
    this.completedOn,
    this.deletedAt,
  });

  final String id;
  final String mediaId;

  /// Null if the user does not know the day anymore.
  final Day? completedOn;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  Viewing deleted(DateTime now) =>
      copyWith(updatedAt: now, deletedAt: () => now);

  /// Fields that may be empty take a function, as in `MediaItem.copyWith`.
  Viewing copyWith({
    required DateTime updatedAt,
    Day? Function()? completedOn,
    DateTime? Function()? deletedAt,
  }) => Viewing(
    id: id,
    mediaId: mediaId,
    completedOn: completedOn == null ? this.completedOn : completedOn(),
    createdAt: createdAt,
    updatedAt: updatedAt,
    deletedAt: deletedAt == null ? this.deletedAt : deletedAt(),
  );
}
