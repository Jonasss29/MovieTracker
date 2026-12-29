import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/start/start_error_screen.dart';
import 'package:movietracker_core/movietracker_core.dart';

class MovieTrackerApp extends StatelessWidget {
  const MovieTrackerApp({
    required this.openDataFolder,
    required this.quit,
    super.key,
  });

  /// Throws a [DataFolderException] if the folder cannot be used.
  final DataFolder Function() openDataFolder;

  /// Ends the app at once. Only for errors at start, when nothing is open yet.
  final VoidCallback quit;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: DesignTokens.blueHour.toTheme(),
      home: _Start(openDataFolder: openDataFolder, quit: quit),
    );
  }
}

/// Opens the data before anything else is shown (SPEC.md §12.1).
class _Start extends StatefulWidget {
  const _Start({required this.openDataFolder, required this.quit});

  final DataFolder Function() openDataFolder;
  final VoidCallback quit;

  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  DataFolderException? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  void _open() {
    try {
      widget.openDataFolder();
      _error = null;
    } on DataFolderException catch (error) {
      _error = error;
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return error == null
        ? const _PlaceholderScreen()
        : StartErrorScreen(
            error: error,
            onRetry: () => setState(_open),
            onQuit: widget.quit,
          );
  }
}

class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen();

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.skyTop,
      body: Center(
        child: Text(
          AppLocalizations.of(context).underConstruction,
          style: TextStyle(color: tokens.text),
        ),
      ),
    );
  }
}
