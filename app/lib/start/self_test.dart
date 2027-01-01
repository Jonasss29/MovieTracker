import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:movietracker/app.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/sky.dart';
import 'package:movietracker/desktop/browser.dart';
import 'package:movietracker/desktop/clipboard.dart';
import 'package:movietracker/start/open_library.dart';
import 'package:movietracker/window/system_window.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// What a start with `--self-test` tries out. The other two change something
/// that belongs to the user, so they have to be asked for.
sealed class SelfTest {
  const SelfTest();

  static const _option = '--self-test';

  /// Null if the app should start as usual.
  static SelfTest? of(List<String> args) =>
      switch (args.where((arg) => arg.startsWith(_option)).firstOrNull) {
        null => null,
        '$_option=clipboard' => const ClipboardSelfTest(),
        final arg when arg.startsWith('$_option=http') => BrowserSelfTest(
          arg.substring(_option.length + 1),
        ),
        _ => const DataSelfTest(),
      };
}

/// `--self-test`: the window and the data.
class DataSelfTest extends SelfTest {
  const DataSelfTest();
}

/// `--self-test=clipboard`: copies an invented link and keeps it there until
/// another program copies something else.
class ClipboardSelfTest extends SelfTest {
  const ClipboardSelfTest();

  /// `tools/` knows it as well and looks for it from outside.
  static const text = 'https://example.org/self-test/é-映画-🎬';
}

/// `--self-test=<link>`: opens that link in the browser.
class BrowserSelfTest extends SelfTest {
  const BrowserSelfTest(this.link);

  final String link;
}

/// What a start with `--self-test` found out (SPEC.md §12.1). Only the exit
/// code leaves the app.
enum SelfTestResult {
  passed(0),
  unexpectedError(1),
  invalidPath(10),
  notWritable(11),
  inUse(12),

  /// Refused, so that a test never touches real data.
  holdsData(13);

  const SelfTestResult(this.exitCode);

  final int exitCode;
}

/// Starts the app as usual, but with a library of its own in the folder for
/// temporary files, and completes as soon as everything has worked or anything
/// goes wrong. Never completes if no window appears, so the caller has to set
/// a time limit.
Future<SelfTestResult> runSelfTest(
  String dataDir, {
  SelfTest test = const DataSelfTest(),
  Future<MediaLibrary> Function(String path) open = openLibrary,
}) async {
  try {
    if (DataFolder.isInUse(dataDir)) return SelfTestResult.inUse;
    if (DataFolder.holdsData(dataDir)) return SelfTestResult.holdsData;
  } on FileSystemException {
    return SelfTestResult.unexpectedError;
  }

  final result = Completer<SelfTestResult>();
  void finish(SelfTestResult value) {
    if (!result.isCompleted) result.complete(value);
  }

  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (_) => finish(SelfTestResult.unexpectedError);
  binding.platformDispatcher.onError = (_, _) {
    finish(SelfTestResult.unexpectedError);
    return true;
  };
  final window = SystemWindow();
  runApp(
    MovieTrackerApp(
      openLibrary: () async {
        try {
          final temporary = DataFolder.open(dataDir).temporary;
          final folder = '$temporary${Platform.pathSeparator}self-test';
          final library = await open(folder);
          unawaited(
            _run(test, library, folder, window, binding).then(
              (_) => finish(SelfTestResult.passed),
              onError: (_) => finish(SelfTestResult.unexpectedError),
            ),
          );
          return library;
        } on DataFolderException catch (error) {
          finish(switch (error.problem) {
            DataFolderProblem.invalidPath => SelfTestResult.invalidPath,
            DataFolderProblem.notWritable => SelfTestResult.notWritable,
            DataFolderProblem.inUse => SelfTestResult.inUse,
          });
          rethrow;
        } on Object {
          finish(SelfTestResult.unexpectedError);
          rethrow;
        }
      },
      window: window,
      sky: createSky(DesignTokens.blueHour),
      quit: () {},
    ),
  );
  return result.future;
}

/// Throws if anything goes wrong.
Future<void> _run(
  SelfTest test,
  MediaLibrary library,
  String folder,
  SystemWindow window,
  WidgetsBinding binding,
) async {
  await _windowIsVisible(binding);
  switch (test) {
    case DataSelfTest():
      await _use(library, folder, window, binding);
    case ClipboardSelfTest():
      await _copy();
    case BrowserSelfTest(:final link):
      if (!await openInBrowser(link)) throw StateError('The link is not open');
  }
}

Future<void> _copy() async {
  const text = ClipboardSelfTest.text;
  if (!await copyProtected(text) || await readClipboard() != text) {
    throw StateError('The text is not in the clipboard');
  }
  // Under Linux, it is only there as long as the app runs.
  while (await readClipboard() == text) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

/// Changes the size of the [window]. Then creates media items before and after
/// encrypting [library] in [folder], and waits until the window shows them.
Future<void> _use(
  MediaLibrary library,
  String folder,
  SystemWindow window,
  WidgetsBinding binding,
) async {
  const first = 'Salt Border 100 % 映画';
  const second = 'Night Ferry 🎬';
  Future<void> add(String title) => library.createItem(
    // The window starts with this status.
    NewItem(title: title, type: MediaType.movie, status: MediaStatus.watching),
  );

  await _resize(window);
  await add(first);
  await _windowShows(binding, [first]);

  await library.encrypt(
    Protection(Password('self-test'), RecoveryKey.generate()),
  );
  // Every database that is not encrypted begins with these characters.
  final start = await File('$folder${Platform.pathSeparator}movietracker.db')
      .openRead(0, 15)
      .expand((bytes) => bytes)
      .toList();
  if (latin1.decode(start) == 'SQLite format 3') {
    throw StateError('The data are not encrypted');
  }
  await add(second);
  await _windowShows(binding, [second, first]);
  await library.close();
}

Future<void> _windowIsVisible(WidgetsBinding binding) async {
  await binding.waitUntilFirstFrameRasterized;
  // The engine on Windows calls a window visible before it is shown. There
  // tools/bin/package.dart looks for the window from outside.
  if (Platform.isWindows) return;
  const visible = {AppLifecycleState.resumed, AppLifecycleState.inactive};
  while (!visible.contains(binding.lifecycleState)) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// Waits until the system reports the size that it was asked for.
Future<void> _resize(SystemWindow window) async {
  const wanted = WindowPlacement(width: 700, height: 600);
  await window.place(wanted);
  while (true) {
    final WindowPlacement(:width, :height) = await window.placement();
    if (width == wanted.width && height == wanted.height) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// Waits until a frame contains all [texts].
Future<void> _windowShows(WidgetsBinding binding, List<String> texts) async {
  final missing = {...texts};
  void search(Element element) {
    if (element.widget case Text(:final data)) missing.remove(data);
    element.visitChildren(search);
  }

  while (missing.isNotEmpty) {
    await binding.endOfFrame;
    missing.addAll(texts);
    search(binding.rootElement!);
  }
}
