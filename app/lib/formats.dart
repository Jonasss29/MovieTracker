import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// A whole number the way the language of the app writes it.
String formatCount(BuildContext context, int count) =>
    NumberFormat.decimalPattern(_localeOf(context)).format(count);

/// A rating, always with one decimal place.
String formatRating(BuildContext context, int tenths) =>
    NumberFormat('0.0', _localeOf(context)).format(tenths / 10);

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

String _localeOf(BuildContext context) =>
    Localizations.localeOf(context).toLanguageTag();
