import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Says what is wrong with a field and how it would be right (SPEC.md §1.3).
/// [entered] is what the user has typed there, for a title with this [status].
String problemText(
  AppLocalizations texts,
  InvalidField problem, {
  required String entered,
  required MediaStatus status,
  required Day today,
}) {
  final (:field, :reason) = problem;
  final (:first, :last) = allowedYears(today);

  return switch (field) {
    ItemField.title =>
      reason == InvalidReason.tooLong ? texts.titleTooLong : texts.titleMissing,
    ItemField.year => texts.yearInvalid('$first', '$last'),
    ItemField.season || ItemField.episode => texts.numberInvalid,
    ItemField.position => texts.positionInvalid,
    ItemField.rating => texts.ratingInvalid,
    ItemField.note => texts.noteTooLong,
    ItemField.details => texts.detailsTooLong,
    ItemField.link =>
      reason == InvalidReason.tooLong ? texts.linkTooLong : texts.linkInvalid,
    ItemField.releaseDate => switch (reason) {
      // While waiting for episodes, the year belongs to the first ones.
      InvalidReason.monthMissing when status == MediaStatus.watchlist =>
        texts.monthMissingOrYear(entered.trim()),
      InvalidReason.monthMissing => texts.monthMissing(entered.trim()),
      InvalidReason.noSuchDay => texts.noSuchDay,
      InvalidReason.outOfRange => texts.yearInvalid('$first', '$last'),
      _ => withReleaseExamples(texts.releaseDateInvalid, today),
    },
    ItemField.completedOn || ItemField.lastWatchedOn => switch (reason) {
      InvalidReason.inFuture => texts.dayInFuture,
      InvalidReason.noSuchDay => texts.noSuchDay,
      InvalidReason.outOfRange => texts.yearInvalid('$first', '${today.year}'),
      _ => texts.dayInvalid(_dayBefore(today)),
    },
    ItemField.tags =>
      reason == InvalidReason.tooLong ? texts.tagTooLong : texts.tagMissing,
    // The user can only choose from the ones that are allowed.
    ItemField.type || ItemField.status => texts.unexpectedError,
  };
}

/// Fills in examples that will be right whenever somebody reads them.
String withReleaseExamples(
  String Function(DateTime month, DateTime monthName, DateTime day) text,
  Day today,
) {
  final soon = DateTime.utc(today.year, today.month + 2, 14);
  return text(soon, soon, soon);
}

/// The same for days that have been.
String dayExamples(AppLocalizations texts, Day today) {
  final day = _dayBefore(today);
  return texts.dayExamples(day, day);
}

DateTime _dayBefore(Day today) =>
    DateTime.utc(today.year, today.month, today.day - 4);
