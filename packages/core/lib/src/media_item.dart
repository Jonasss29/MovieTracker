import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/media_status.dart';
import 'package:movietracker_core/src/media_type.dart';

/// A movie or a series (SPEC.md §2.1). Null always means "not known".
///
/// Deliberately has no [toString] of its own, so that no content ends up in an
/// error message.
class MediaItem {
  const MediaItem({
    required this.id,
    required this.type,
    required this.title,
    required this.status,
    required this.statusChangedAt,
    required this.createdAt,
    required this.updatedAt,
    this.year,
    this.season,
    this.episode,
    this.positionSeconds,
    this.ratingTenths,
    this.favorite = false,
    this.note,
    this.details,
    this.link,
    this.lastWatchedOn,
    this.releaseDate,
    this.releaseHintHidden = false,
    this.deletedAt,
  });

  final String id;
  final MediaType type;
  final String title;
  final int? year;
  final MediaStatus status;
  final DateTime statusChangedAt;

  /// The current or next episode, not the last one watched.
  final int? season;
  final int? episode;

  /// Position in the movie or in the current episode.
  final int? positionSeconds;
  final int? ratingTenths;
  final bool favorite;

  /// One line, also visible in the list.
  final String? note;
  final String? details;
  final String? link;
  final Day? lastWatchedOn;
  final ReleaseDate? releaseDate;

  /// Whether the user has dismissed the hint that this is newly released.
  final bool releaseHintHidden;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// Fields that may be empty take a function, so that `year: () => null`
  /// clears the year and leaving it out keeps it.
  MediaItem copyWith({
    MediaType? type,
    String? title,
    int? Function()? year,
    MediaStatus? status,
    DateTime? statusChangedAt,
    int? Function()? season,
    int? Function()? episode,
    int? Function()? positionSeconds,
    int? Function()? ratingTenths,
    bool? favorite,
    String? Function()? note,
    String? Function()? details,
    String? Function()? link,
    Day? Function()? lastWatchedOn,
    ReleaseDate? Function()? releaseDate,
    bool? releaseHintHidden,
    DateTime? updatedAt,
    DateTime? Function()? deletedAt,
  }) => MediaItem(
    id: id,
    type: type ?? this.type,
    title: title ?? this.title,
    year: year == null ? this.year : year(),
    status: status ?? this.status,
    statusChangedAt: statusChangedAt ?? this.statusChangedAt,
    season: season == null ? this.season : season(),
    episode: episode == null ? this.episode : episode(),
    positionSeconds: positionSeconds == null
        ? this.positionSeconds
        : positionSeconds(),
    ratingTenths: ratingTenths == null ? this.ratingTenths : ratingTenths(),
    favorite: favorite ?? this.favorite,
    note: note == null ? this.note : note(),
    details: details == null ? this.details : details(),
    link: link == null ? this.link : link(),
    lastWatchedOn: lastWatchedOn == null ? this.lastWatchedOn : lastWatchedOn(),
    releaseDate: releaseDate == null ? this.releaseDate : releaseDate(),
    releaseHintHidden: releaseHintHidden ?? this.releaseHintHidden,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt == null ? this.deletedAt : deletedAt(),
  );

  List<Object?> get _fields => [
    id,
    type,
    title,
    year,
    status,
    statusChangedAt,
    season,
    episode,
    positionSeconds,
    ratingTenths,
    favorite,
    note,
    details,
    link,
    lastWatchedOn,
    releaseDate,
    releaseHintHidden,
    createdAt,
    updatedAt,
    deletedAt,
  ];

  @override
  bool operator ==(Object other) {
    if (other is! MediaItem) return false;
    final others = other._fields;
    return _fields.indexed.every((field) => field.$2 == others[field.$1]);
  }

  @override
  int get hashCode => Object.hashAll(_fields);
}
