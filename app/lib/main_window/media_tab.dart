import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// The tabs in their order (SPEC.md §3.2).
enum MediaTab {
  all(null),
  watching(MediaStatus.watching),
  watchlist(MediaStatus.watchlist),
  awaitingEpisodes(MediaStatus.awaitingEpisodes),
  paused(MediaStatus.paused),
  watched(MediaStatus.watched),
  dropped(MediaStatus.dropped);

  const MediaTab(this.status);

  /// Only media items with this status are in the tab. Null for all.
  final MediaStatus? status;

  String label(AppLocalizations texts) => switch (this) {
    all => texts.tabAll,
    watching => texts.statusWatching,
    watchlist => texts.statusWatchlist,
    awaitingEpisodes => texts.statusAwaitingEpisodes,
    paused => texts.statusPaused,
    watched => texts.statusWatched,
    dropped => texts.statusDropped,
  };

  /// For windows that are not wide.
  String shortLabel(AppLocalizations texts) =>
      this == awaitingEpisodes ? texts.tabAwaitingShort : label(texts);

  /// What the tab is for, shown as long as it is empty.
  String explanation(AppLocalizations texts) => switch (this) {
    all => texts.tabAllEmpty,
    watching => texts.tabWatchingEmpty,
    watchlist => texts.tabWatchlistEmpty,
    awaitingEpisodes => texts.tabAwaitingEmpty,
    paused => texts.tabPausedEmpty,
    watched => texts.tabWatchedEmpty,
    dropped => texts.tabDroppedEmpty,
  };
}
