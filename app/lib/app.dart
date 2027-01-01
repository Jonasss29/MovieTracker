import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/provisional_screen.dart';
import 'package:movietracker/start/start_error_screen.dart';
import 'package:movietracker_core/movietracker_core.dart';

class MovieTrackerApp extends StatelessWidget {
  const MovieTrackerApp({
    required this.openLibrary,
    required this.quit,
    this.texts = AppLocalizations.delegate,
    super.key,
  });

  /// Whatever it throws ends up in the [StartErrorScreen].
  final Future<MediaLibrary> Function() openLibrary;

  /// Ends the app at once. Only for errors at start, when nothing is open yet.
  final VoidCallback quit;

  /// Lets tests replace all texts.
  final LocalizationsDelegate<AppLocalizations> texts;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      // The first one for a type wins.
      localizationsDelegates: [
        texts,
        ...AppLocalizations.localizationsDelegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: DesignTokens.blueHour.toTheme(),
      home: _Start(openLibrary: openLibrary, quit: quit),
    );
  }
}

/// Opens the data before anything else is shown (SPEC.md §12.1).
class _Start extends StatefulWidget {
  const _Start({required this.openLibrary, required this.quit});

  final Future<MediaLibrary> Function() openLibrary;
  final VoidCallback quit;

  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  late final AppLifecycleListener _lifecycle;
  MediaLibrary? _library;
  Object? _error;
  bool _isOpening = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onExitRequested: _close);
    unawaited(_open());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    // A second attempt at the same time would find the folder in use.
    if (_isOpening) return;
    _isOpening = true;
    try {
      _library = await widget.openLibrary();
    } on Object catch (error) {
      _error = error;
    }
    _isOpening = false;
    if (mounted) setState(() {});
  }

  /// The system asks before it closes the window.
  Future<AppExitResponse> _close() async {
    await _library?.close();
    return AppExitResponse.exit;
  }

  @override
  Widget build(BuildContext context) {
    final library = _library;
    final error = _error;
    if (library != null) return ProvisionalScreen(library: library);
    if (error == null) return const Scaffold();
    return StartErrorScreen(
      error: error,
      onRetry: () => unawaited(_open()),
      onQuit: widget.quit,
    );
  }
}
