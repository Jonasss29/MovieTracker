import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Says what is wrong with a field and how it would be right (SPEC.md §1.3).
/// [entered] is what the user has typed there.
String problemText(
  AppLocalizations texts,
  InvalidField problem, {
  required String entered,
  required Day today,
}) {
  final (:field, :reason) = problem;
  String year() {
    final (:first, :last) = allowedYears(today);
    return texts.yearInvalid('$first', '$last');
  }

  return switch (field) {
    ItemField.title =>
      reason == InvalidReason.tooLong ? texts.titleTooLong : texts.titleMissing,
    ItemField.year => year(),
    ItemField.season || ItemField.episode => texts.numberInvalid,
    ItemField.position => texts.positionInvalid,
    ItemField.rating => texts.ratingInvalid,
    ItemField.note => texts.noteTooLong,
    ItemField.details => texts.detailsTooLong,
    ItemField.link =>
      reason == InvalidReason.tooLong ? texts.linkTooLong : texts.linkInvalid,
    ItemField.releaseDate => switch (reason) {
      InvalidReason.monthMissing => texts.monthMissing(entered.trim()),
      InvalidReason.outOfRange => year(),
      _ => texts.releaseDateInvalid,
    },
    ItemField.completedOn || ItemField.lastWatchedOn =>
      reason == InvalidReason.inFuture ? texts.dayInFuture : texts.dayInvalid,
    ItemField.tags =>
      reason == InvalidReason.tooLong ? texts.tagTooLong : texts.tagMissing,
    // The user can only choose from the ones that are allowed.
    ItemField.type || ItemField.status => texts.unexpectedError,
  };
}
