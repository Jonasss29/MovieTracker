import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Between several values in one line.
const valueSeparator = ' · ';

/// A whole number the way the language of the app writes it.
String formatCount(AppLocalizations texts, int count) =>
    NumberFormat.decimalPattern(texts.localeName).format(count);

/// A rating, always with one decimal place.
String formatRating(AppLocalizations texts, int tenths) =>
    NumberFormat('0.0', texts.localeName).format(tenths / 10);

/// Hours, minutes and seconds, such as `0:47:10`.
String formatPosition(int seconds) => [
  '${seconds ~/ 3600}',
  for (final part in [seconds ~/ 60 % 60, seconds % 60])
    '$part'.padLeft(2, '0'),
].join(':');

String formatDay(AppLocalizations texts, Day day) =>
    texts.day(DateTime.utc(day.year, day.month, day.day));

String formatReleaseDate(AppLocalizations texts, ReleaseDate date) =>
    switch (date) {
      ReleaseDate(:final year, :final month, :final day?) => texts.day(
        DateTime.utc(year, month, day),
      ),
      ReleaseDate(:final year, :final month) => texts.month(
        DateTime.utc(year, month),
      ),
    };

/// The same with the day of the week and the name of the month.
String formatReleaseDateInWords(AppLocalizations texts, ReleaseDate date) =>
    switch (date) {
      ReleaseDate(:final year, :final month, :final day?) => texts.dayInWords(
        DateTime.utc(year, month, day),
      ),
      ReleaseDate(:final year, :final month) => texts.monthInWords(
        DateTime.utc(year, month),
      ),
    };

/// The name of the computer in a [link], which says enough about where it leads
/// (SPEC.md §4.1).
String linkHost(String link) {
  final host = Uri.parse(link).host;
  try {
    return Uri.decodeComponent(host);
  } on Object {
    return host;
  }
}

String typeText(AppLocalizations texts, MediaType type) => switch (type) {
  MediaType.movie => texts.movie,
  MediaType.series => texts.series,
};

String statusText(AppLocalizations texts, MediaStatus status) =>
    switch (status) {
      MediaStatus.watchlist => texts.statusWatchlist,
      MediaStatus.watching => texts.statusWatching,
      MediaStatus.paused => texts.statusPaused,
      MediaStatus.awaitingEpisodes => texts.statusAwaitingEpisodes,
      MediaStatus.dropped => texts.statusDropped,
      MediaStatus.watched => texts.statusWatched,
    };

/// What a series is waiting for, which follows from its episode (SPEC.md §2.6).
/// Null if that is not known.
String? awaitedText(AppLocalizations texts, MediaItem item) => switch (item) {
  MediaItem(:final season?, episode: 1) => texts.awaitedSeason(season),
  MediaItem(:final season?, :final episode?) => texts.seasonAndEpisode(
    season,
    episode,
  ),
  _ => null,
};

/// Where the user is in a movie or series.
String progressText(AppLocalizations texts, MediaItem item) {
  final MediaItem(:type, :status, :season, :episode, :positionSeconds) = item;
  if (status == MediaStatus.awaitingEpisodes) {
    final awaited = awaitedText(texts, item);
    return awaited == null ? texts.waitsForEpisodes : texts.waitsFor(awaited);
  }
  final known = [
    if (season != null && episode != null)
      texts.seasonAndEpisode(season, episode),
    if (positionSeconds != null) formatPosition(positionSeconds),
  ];
  if (known.isNotEmpty) return known.join(valueSeparator);
  return status == MediaStatus.watched
      ? texts.completelyWatched
      : type == MediaType.series || status == MediaStatus.watchlist
      ? texts.notStarted
      : texts.noPosition;
}

/// The beginning of a [text] where there is no room for all of it.
String shorten(AppLocalizations texts, String text, {int length = 60}) {
  final characters = text.characters;
  return characters.length <= length
      ? text
      : texts.shortened(characters.take(length).toString().trim());
}

/// How long ago [day] was. The further away it is, the less exact.
String formatAgo(AppLocalizations texts, Day day, Day today) =>
    switch (today.daysSince(day)) {
      // The clock has been set back (SPEC.md §13.2).
      < 0 => formatDay(texts, day),
      0 => texts.today,
      1 => texts.yesterday,
      final days && < 14 => texts.daysAgo(days),
      final days && < 60 => texts.weeksAgo((days / 7).round()),
      final days && < 730 => texts.monthsAgo((days / 30.4).round()),
      final days => texts.yearsAgo((days / 365.25).round()),
    };
