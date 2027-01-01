import 'package:flutter/widgets.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/media_tab.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// What the list shows about an entry besides its title (SPEC.md §3.2).
enum ItemColumn {
  year(58, sort: ItemSort.year, isDim: true),
  status(130),
  progress(130, share: 0.5),
  awaited(130, share: 0.5),
  tags(120, share: 1.1, isDim: true),
  rating(56, sort: ItemSort.rating),
  releaseDate(120, share: 0.8, sort: ItemSort.releaseDate),
  updated(120, share: 0.3, sort: ItemSort.updated, isDim: true),
  lastWatched(120, share: 0.5, sort: ItemSort.lastWatched, isDim: true),
  watchedOn(120, share: 0.5, sort: ItemSort.lastWatched, isDim: true),
  noted(120, share: 0.7, sort: ItemSort.statusChanged, isDim: true),
  paused(120, share: 0.7, sort: ItemSort.statusChanged, isDim: true);

  const ItemColumn(
    this.minWidth, {
    this.share = 0,
    this.sort,
    this.isDim = false,
  });

  final double minWidth;

  /// How much it gets of the room that is left. The title has 1.6.
  final double share;

  /// Null if the list cannot be sorted by it.
  final ItemSort? sort;

  /// Whether it is less important.
  final bool isDim;

  String label(AppLocalizations texts) => switch (this) {
    year => texts.columnYear,
    status => texts.columnStatus,
    progress => texts.columnProgress,
    awaited => texts.columnAwaited,
    tags => texts.columnTags,
    rating => texts.columnRating,
    releaseDate => texts.columnReleaseDate,
    updated => texts.columnUpdated,
    lastWatched => texts.columnLastWatched,
    watchedOn => texts.columnWatchedOn,
    noted => texts.columnNoted,
    paused => texts.columnPaused,
  };

  /// Null if nothing is known.
  String? valueOf(BuildContext context, TaggedItem entry, Day today) {
    final texts = AppLocalizations.of(context);
    final item = entry.item;
    String ago(DateTime moment) => formatAgo(texts, Day.of(moment), today);
    return switch (this) {
      year => item.year?.toString(),
      status => statusText(texts, item.status),
      progress => _progress(texts, item),
      awaited => _awaited(texts, item),
      tags =>
        entry.tags.isEmpty
            ? null
            : [for (final tag in entry.tags) tag.name].join(', '),
      rating => switch (item.ratingTenths) {
        null => null,
        final tenths => formatRating(context, tenths),
      },
      releaseDate => switch (item.releaseDate) {
        null => null,
        final date => formatReleaseDate(texts, date),
      },
      updated => ago(item.updatedAt),
      lastWatched => switch (item.lastWatchedOn) {
        null => null,
        final day => formatAgo(texts, day, today),
      },
      watchedOn => switch (item.lastWatchedOn) {
        null => null,
        final day => formatDay(texts, day),
      },
      noted || paused => ago(item.statusChangedAt),
    };
  }
}

/// Between several values in one line.
const valueSeparator = ' · ';

/// The name of a status is also the one of its tab.
String statusText(AppLocalizations texts, MediaStatus status) =>
    MediaTab.values.singleWhere((tab) => tab.status == status).label(texts);

String? _progress(AppLocalizations texts, MediaItem item) {
  final MediaItem(:season, :episode, :positionSeconds) = item;
  final parts = [
    if (season != null && episode != null) texts.episode(season, episode),
    if (positionSeconds != null) formatPosition(positionSeconds),
  ];
  return parts.isEmpty ? null : parts.join(valueSeparator);
}

/// SPEC.md §2.6: what a series is waiting for follows from its episode.
String? _awaited(AppLocalizations texts, MediaItem item) => switch (item) {
  MediaItem(:final season?, episode: 1) => texts.awaitedSeason(season),
  MediaItem(:final season?, :final episode?) => texts.awaitedEpisode(
    season,
    episode,
  ),
  _ => null,
};
