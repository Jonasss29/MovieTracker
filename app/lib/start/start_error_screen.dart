import 'package:flutter/material.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Tells why the app cannot start (SPEC.md §13.1). Deliberately plain, its
/// design follows together with the lock screen.
class StartErrorScreen extends StatelessWidget {
  const StartErrorScreen({
    required this.error,
    required this.onRetry,
    required this.onQuit,
    super.key,
  });

  final DataFolderException error;
  final VoidCallback onRetry;
  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final (title, help) = switch (error.problem) {
      DataFolderProblem.invalidPath => (
        texts.dataFolderInvalid,
        texts.dataFolderInvalidHelp,
      ),
      DataFolderProblem.notWritable => (
        texts.dataFolderNotWritable,
        texts.dataFolderNotWritableHelp,
      ),
      DataFolderProblem.inUse => (
        texts.dataFolderInUse,
        texts.dataFolderInUseHelp,
      ),
    };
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
                if (error.problem == DataFolderProblem.notWritable)
                  Text(error.path),
                Text(help),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    // The command line stays the same, so trying again is
                    // pointless if it is wrong.
                    if (error.problem != DataFolderProblem.invalidPath)
                      FilledButton(
                        autofocus: true,
                        onPressed: onRetry,
                        child: Text(texts.retry),
                      ),
                    FilledButton.tonal(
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
}
