import 'package:flutter/material.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/storage_problem_text.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Tells why the app cannot start (SPEC.md §13.1). Deliberately plain, its
/// design follows together with the lock screen, and so do the actions that
/// bring back a backup or start all over.
class StartErrorScreen extends StatelessWidget {
  const StartErrorScreen({
    required this.error,
    required this.onRetry,
    required this.onQuit,
    super.key,
  });

  final Object error;
  final VoidCallback onRetry;
  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final (:title, :detail, :help, :canRetry) = _describe(texts);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 16,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                if (detail != null) Text(detail),
                Text(help),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (canRetry)
                      FilledButton(
                        autofocus: true,
                        onPressed: onRetry,
                        child: Text(texts.retry),
                      ),
                    FilledButton.tonal(
                      autofocus: !canRetry,
                      onPressed: onQuit,
                      child: Text(texts.quit),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  _Description _describe(AppLocalizations texts) => switch (error) {
    DataFolderException(:final problem, :final path) => switch (problem) {
      DataFolderProblem.invalidPath => (
        title: texts.dataFolderInvalid,
        detail: null,
        help: texts.dataFolderInvalidHelp,
        // The command line stays the same.
        canRetry: false,
      ),
      DataFolderProblem.notWritable => (
        title: texts.dataFolderNotWritable,
        detail: path,
        help: texts.dataFolderNotWritableHelp,
        canRetry: true,
      ),
      DataFolderProblem.inUse => (
        title: texts.dataFolderInUse,
        detail: null,
        help: texts.dataFolderInUseHelp,
        canRetry: true,
      ),
    },
    WrongSecretException() => (
      title: texts.locked,
      detail: null,
      help: texts.lockedHelp,
      canRetry: false,
    ),
    StorageException(:final problem, :final code, :final writtenBy) => (
      title: storageProblemText(texts, problem),
      detail: writtenBy != null
          ? texts.writtenBy(writtenBy)
          : code != null
          ? texts.errorCode('$code')
          : null,
      help: switch (problem) {
        StorageProblem.damaged => texts.databaseDamagedHelp,
        StorageProblem.databaseMissing => texts.databaseMissingHelp,
        StorageProblem.keysMissing => texts.keysMissingHelp,
        StorageProblem.newerVersion => texts.newerVersionHelp,
        StorageProblem.upgradeFailed => texts.upgradeFailedHelp,
        StorageProblem.diskFull => texts.diskFullHelp,
        StorageProblem.unavailable => texts.dataFolderUnavailableHelp,
        StorageProblem.notEnoughMemory ||
        StorageProblem.unexpected => texts.unexpectedErrorHelp,
      },
      canRetry: !const {
        StorageProblem.damaged,
        StorageProblem.databaseMissing,
        StorageProblem.newerVersion,
      }.contains(problem),
    ),
    _ => (
      title: texts.unexpectedError,
      detail: null,
      help: texts.unexpectedErrorHelp,
      canRetry: true,
    ),
  };
}

typedef _Description = ({
  String title,
  String? detail,
  String help,
  bool canRetry,
});
