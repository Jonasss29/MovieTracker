import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/main_window.dart';
import 'package:movietracker/main_window/window_size.dart';
import 'package:movietracker/new_title/new_title_draft.dart';
import 'package:movietracker/start/start_error_screen.dart';
import 'package:movietracker/window/system_window.dart';
import 'package:movietracker_core/movietracker_core.dart';

class MovieTrackerApp extends StatelessWidget {
  const MovieTrackerApp({
    required this.openLibrary,
    required this.window,
    required this.quit,
    this.sky,
    this.texts = AppLocalizations.delegate,
    super.key,
  });

  /// Whatever it throws ends up in the [StartErrorScreen].
  final Future<MediaLibrary> Function() openLibrary;

  final SystemWindow window;

  /// The picture behind the main window. Without it, there is only a color.
  final Future<ui.Image>? sky;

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
      builder: (context, child) => ValueListenableBuilder(
        valueListenable: window.lessMotion,
        builder: (context, lessMotion, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations:
                lessMotion || MediaQuery.disableAnimationsOf(context),
          ),
          child: child!,
        ),
        child: child,
      ),
      home: _Start(
        openLibrary: openLibrary,
        window: window,
        sky: sky,
        quit: quit,
      ),
    );
  }
}

/// Opens the data before anything else is shown (SPEC.md §12.1).
///
/// The window appears with its first frame. That one waits until the window is
/// where it was last time, because this is saved together with the data.
class _Start extends StatefulWidget {
  const _Start({
    required this.openLibrary,
    required this.window,
    required this.sky,
    required this.quit,
  });

  final Future<MediaLibrary> Function() openLibrary;
  final SystemWindow window;
  final Future<ui.Image>? sky;
  final VoidCallback quit;

  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  late final AppLifecycleListener _lifecycle;

  /// Shows that the app has started, even if the data need longer.
  late final Timer _patience;
  MediaLibrary? _library;
  DraftKeeper? _drafts;
  NewTitleDraft? _draft;
  WindowSplit? _split;
  ui.Image? _sky;
  Object? _error;
  bool _isOpening = false;
  bool _isWindowVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.deferFirstFrame();
    _patience = Timer(const Duration(seconds: 1), _showWindow);
    _lifecycle = AppLifecycleListener(
      onExitRequested: _close,
      // Nobody can shut down the computer without leaving the window, and then
      // the system does not ask before it ends the app.
      onInactive: () => unawaited(_tryToSave(_drafts?.save)),
    );
    unawaited(_open());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tokens = DesignTokens.of(context);
    unawaited(
      widget.window.paintTitleBar(background: tokens.skyTop, text: tokens.text),
    );
  }

  @override
  void dispose() {
    _showWindow();
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    // A second attempt at the same time would find the folder in use.
    if (_isOpening) return;
    _isOpening = true;
    try {
      final library = _library = await widget.openLibrary();
      await _readDraft(_drafts = DraftKeeper(library));
      await _prepareWindow(library, _split = WindowSplit(library));
    } on Object catch (error) {
      _error = error;
    }
    _isOpening = false;
    if (!mounted) return;
    setState(() {});
    _showWindow();
  }

  Future<void> _readDraft(DraftKeeper drafts) async {
    try {
      _draft = await drafts.read();
    } on Object {
      // If nothing can be read, the list says so.
    }
  }

  Future<void> _prepareWindow(MediaLibrary library, WindowSplit split) async {
    try {
      await split.read();
      await widget.window.readLessMotion();
      final placement = WindowPlacement.tryDecode(
        await library.setting(Setting.window),
      );
      if (placement != null) await widget.window.place(placement);
      // Last, because it takes the longest and is not done here.
      _sky = await widget.sky;
    } on Object {
      // Only about looks, so the app starts without it.
    }
  }

  void _showWindow() {
    if (_isWindowVisible) return;
    _isWindowVisible = true;
    _patience.cancel();
    WidgetsBinding.instance.allowFirstFrame();
  }

  Future<void> _tryToSave(Future<void> Function()? save) async {
    try {
      await save?.call();
    } on Object {
      // Closing never asks (SPEC.md §12.1).
    }
  }

  /// The system asks before it closes the window.
  Future<ui.AppExitResponse> _close() async {
    final library = _library;
    if (library != null) {
      try {
        final placement = await widget.window.placement();
        await library.saveSetting(Setting.window, placement.encode());
      } on Object {
        // Not worth keeping the app open: the next start uses an older size.
      }
      await _tryToSave(_drafts?.close);
      await library.close();
    }
    return ui.AppExitResponse.exit;
  }

  @override
  Widget build(BuildContext context) {
    final library = _library;
    final error = _error;
    if (library != null) {
      return _isOpening
          ? const Scaffold()
          : MainWindow(
              library: library,
              sky: _sky,
              split: _split!,
              drafts: _drafts!,
              draft: _draft,
            );
    }
    if (error == null) return const Scaffold();
    return StartErrorScreen(
      error: error,
      onRetry: () => unawaited(_open()),
      onQuit: widget.quit,
    );
  }
}
