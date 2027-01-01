import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// The words that the fields for dates understand.
DateWords dateWordsOf(AppLocalizations texts) => DateWords(
  months: [
    for (final month in texts.monthNames.split(';'))
      [for (final name in month.split(',')) name.trim()],
  ],
  yesterday: texts.yesterday,
  today: texts.today,
  tomorrow: texts.tomorrow,
);
