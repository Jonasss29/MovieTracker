import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/media_status.dart';
import 'package:movietracker_core/src/media_type.dart';

/// What the user enters for a new title (SPEC.md §5).
///
/// Fields that do not exist for [status] and [type] are ignored, so that the
/// window can keep them while the user tries another status.
class NewItem {
  const NewItem({
    required this.title,
    required this.type,
    required this.status,
    this.year,
    this.season,
    this.episode,
    this.positionSeconds,
    this.ratingTenths,
    this.favorite = false,
    this.note,
    this.details,
    this.link,
    this.releaseDate,
    this.completedOn,
    this.tags = const [],
  });

  final String title;
  final MediaType type;
  final MediaStatus status;
  final int? year;

  /// If only one of the two is known, the other one becomes 1.
  final int? season;
  final int? episode;
  final int? positionSeconds;
  final int? ratingTenths;
  final bool favorite;
  final String? note;
  final String? details;
  final String? link;
  final ReleaseDate? releaseDate;

  /// Only for [MediaStatus.watched]. Null if the day is not known.
  final Day? completedOn;

  /// Names. The ones that do not exist yet are created.
  final List<String> tags;
}

/// New values for single fields. What is left out stays as it is.
///
/// Fields that may be empty take a function: `year: () => null` clears the
/// year. The status has its own command.
class ItemEdit {
  const ItemEdit({
    this.type,
    this.title,
    this.year,
    this.season,
    this.episode,
    this.positionSeconds,
    this.ratingTenths,
    this.favorite,
    this.note,
    this.details,
    this.link,
    this.lastWatchedOn,
    this.releaseDate,
    this.releaseHintHidden,
  });

  final MediaType? type;
  final String? title;
  final int? Function()? year;

  /// If the other one of the two is not known yet, it becomes 1.
  final int? season;
  final int? episode;

  /// Cleared by another [season] or [episode] if it is left out.
  final int? Function()? positionSeconds;
  final int? Function()? ratingTenths;
  final bool? favorite;
  final String? Function()? note;
  final String? Function()? details;
  final String? Function()? link;

  /// Not for [MediaStatus.watched], where it follows from the viewings. If it
  /// is left out, another [season], [episode] or [positionSeconds] sets it to
  /// today.
  final Day? Function()? lastWatchedOn;
  final ReleaseDate? Function()? releaseDate;
  final bool? releaseHintHidden;
}

/// What a button or a key does to the episode (SPEC.md §4.2).
enum EpisodeStep {
  forward,

  /// Ends at the first episode of the season.
  back,
  nextSeason,
}
