import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// One sentence that says what has happened, without any content.
String storageProblemText(AppLocalizations texts, StorageProblem problem) =>
    switch (problem) {
      StorageProblem.damaged => texts.databaseDamaged,
      StorageProblem.databaseMissing => texts.databaseMissing,
      StorageProblem.keysMissing => texts.keysMissing,
      StorageProblem.newerVersion => texts.newerVersion,
      StorageProblem.upgradeFailed => texts.upgradeFailed,
      StorageProblem.diskFull => texts.diskFull,
      StorageProblem.unavailable => texts.dataFolderUnavailable,
      // Only happens when unlocking, which has no screen yet.
      StorageProblem.notEnoughMemory ||
      StorageProblem.unexpected => texts.unexpectedError,
    };
