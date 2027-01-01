import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/item_rules.dart';
import 'package:movietracker_core/src/media_item.dart';
import 'package:movietracker_core/src/media_status.dart';

/// Whether something the user waits for is out (SPEC.md §2.6). Follows from the
/// date and is never saved.
enum ReleaseState {
  upcoming,

  /// Out since its release date, and the user has not dismissed the hint.
  newlyReleased,
  released,
}

extension MediaItemRelease on MediaItem {
  /// Null if the user does not wait for it or if nothing is known.
  ReleaseState? releaseState(Day today) {
    if (!hasReleaseDate(status)) return null;
    final MediaItem(:releaseDate, :year) = this;
    if (releaseDate != null) {
      if (!releaseDate.isReleasedOn(today)) return ReleaseState.upcoming;
      return releaseHintHidden
          ? ReleaseState.released
          : ReleaseState.newlyReleased;
    }
    // While waiting for episodes, the year is the one the series has started.
    if (year == null || status != MediaStatus.watchlist) return null;
    return year > today.year ? ReleaseState.upcoming : ReleaseState.released;
  }
}
