import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/app.dart';
import 'package:movietracker/app_version.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/l10n/generated/app_localizations_de.dart';
import 'package:movietracker/window/system_window.dart';
import 'package:movietracker_core/movietracker_core.dart';

import 'fake_library.dart';
import 'fake_window.dart';

void main() {
  final texts = AppLocalizationsDe();

  Future<void> start(
    WidgetTester tester,
    FutureOr<MediaLibrary> Function() openLibrary, {
    SystemWindow? window,
    VoidCallback? quit,
  }) async {
    await tester.pumpWidget(
      MovieTrackerApp(
        openLibrary: () async => openLibrary(),
        window: window ?? FakeWindow(),
        quit: quit ?? () {},
      ),
    );
    await tester.pumpAndSettle();
  }

  test('the version is the one in pubspec.yaml', () {
    expect(
      File('pubspec.yaml').readAsLinesSync(),
      contains('version: $appVersion'),
    );
  });

  testWidgets('shows nothing until the data are open', (tester) async {
    final library = Completer<MediaLibrary>();
    await start(tester, () => library.future);

    expect(find.byType(Text), findsNothing);
    final window = tester.widget<Material>(find.byType(Material).first);
    expect(window.color, DesignTokens.blueHour.skyTop);

    library.complete(FakeLibrary());
    await tester.pumpAndSettle();
    expect(find.text(texts.noItems), findsOneWidget);
  });

  testWidgets('falls back to German on systems in other languages', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await start(tester, FakeLibrary.new);

    expect(find.text(texts.noItems), findsOneWidget);
  });

  testWidgets('closes the data before the window', (tester) async {
    final library = FakeLibrary();
    await start(tester, () => library);

    final response = await tester.binding.handleRequestAppExit();

    expect(response, AppExitResponse.exit);
    expect(library.isClosed, isTrue);
  });

  group('the window', () {
    const placement = WindowPlacement(
      left: -700,
      top: 20,
      width: 900.5,
      height: 600,
      isMaximized: true,
    );

    Matcher hasSameValues(WindowPlacement other) =>
        isA<WindowPlacement>().having((it) => it.toMap(), 'map', other.toMap());

    testWidgets('opens where it was closed', (tester) async {
      final library = FakeLibrary();
      await start(
        tester,
        () => library,
        window: FakeWindow()..current = placement,
      );
      await tester.binding.handleRequestAppExit();

      final window = FakeWindow();
      await tester.pumpWidget(const SizedBox());
      await start(tester, () => library, window: window);

      expect(window.placedAt, hasSameValues(placement));
    });

    testWidgets('stays where it is at the first start', (tester) async {
      final window = FakeWindow();
      await start(tester, FakeLibrary.new, window: window);

      expect(window.placedAt, isNull);
      expect(window.titleBar, DesignTokens.blueHour.skyTop);
    });

    test('ignores a placement nobody can read', () {
      for (final text in [
        null,
        '',
        '[]',
        '{}',
        '{"left":1,"top":2,"width":"3","height":4,"maximized":false}',
        '{"left":1.5,"top":2,"width":3,"height":4,"maximized":false}',
      ]) {
        expect(WindowPlacement.tryDecode(text), isNull, reason: text);
      }
      expect(
        WindowPlacement.tryDecode(
          const WindowPlacement(width: 1, height: 2).encode(),
        ),
        hasSameValues(const WindowPlacement(width: 1, height: 2)),
      );
    });

    testWidgets('never keeps the app from starting or closing', (tester) async {
      final library = FakeLibrary()
        ..settings[Setting.window] = placement.encode();
      await start(
        tester,
        () => library,
        window: FakeWindow()..error = StateError('broken'),
      );
      expect(find.text(texts.noItems), findsOneWidget);

      await tester.binding.handleRequestAppExit();
      expect(library.isClosed, isTrue);
    });

    testWidgets('appears with the data, but never after more than a second', (
      tester,
    ) async {
      final library = Completer<MediaLibrary>();
      await start(tester, () => library.future);
      expect(tester.binding.sendFramesToEngine, isFalse);

      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.sendFramesToEngine, isTrue);

      library.complete(FakeLibrary());
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await start(tester, FakeLibrary.new);
      expect(tester.binding.sendFramesToEngine, isTrue);
    });

    testWidgets('moves nothing if Windows asks for less motion', (
      tester,
    ) async {
      final window = FakeWindow();
      await start(tester, FakeLibrary.new, window: window);
      bool isStill() => MediaQuery.disableAnimationsOf(
        tester.element(find.text(texts.noItems)),
      );
      expect(isStill(), isFalse);

      window.lessMotion.value = true;
      await tester.pump();
      expect(isStill(), isTrue);
    });
  });

  group('if the data cannot be opened', () {
    testWidgets('names the folder that is not writable', (tester) async {
      const path = '/some/folder/data';
      await start(
        tester,
        () => throw const DataFolderException(
          DataFolderProblem.notWritable,
          path,
        ),
      );

      expect(find.text(texts.dataFolderNotWritable), findsOneWidget);
      expect(find.text(path), findsOneWidget);
    });

    testWidgets('names the version that has saved them', (tester) async {
      await start(
        tester,
        () => throw const StorageException(
          StorageProblem.newerVersion,
          writtenBy: '1.2.3',
        ),
      );

      expect(find.text(texts.writtenBy('1.2.3')), findsOneWidget);
    });

    testWidgets('never shows what an unexpected error says', (tester) async {
      await start(tester, () => throw StateError('Salt Border'));

      expect(find.text(texts.unexpectedError), findsOneWidget);
      expect(find.textContaining('Salt Border'), findsNothing);
    });

    for (final MapEntry(key: error, value: canRetry) in {
      const DataFolderException(DataFolderProblem.invalidPath, ''): false,
      const DataFolderException(DataFolderProblem.inUse, ''): true,
      const StorageException(StorageProblem.damaged): false,
      const StorageException(StorageProblem.databaseMissing): false,
      const StorageException(StorageProblem.keysMissing): true,
      const StorageException(StorageProblem.newerVersion): false,
      const StorageException(StorageProblem.upgradeFailed): true,
      const StorageException(StorageProblem.diskFull): true,
      const StorageException(StorageProblem.unavailable): true,
      const WrongSecretException(): false,
    }.entries) {
      final problem = switch (error) {
        DataFolderException(:final problem) => problem.name,
        StorageException(:final problem) => problem.name,
        _ => 'locked',
      };
      testWidgets(
        'offers to ${canRetry ? 'try again or quit' : 'quit only'}: $problem',
        (tester) async {
          await start(tester, () => throw error);

          expect(
            find.text(texts.retry),
            canRetry ? findsOneWidget : findsNothing,
          );
          expect(find.text(texts.quit), findsOneWidget);
        },
      );
    }

    testWidgets('starts as soon as the other app is closed', (tester) async {
      var inUse = true;
      await start(
        tester,
        () => inUse
            ? throw const DataFolderException(DataFolderProblem.inUse, '')
            : FakeLibrary(),
      );

      await tester.tap(find.text(texts.retry));
      await tester.pumpAndSettle();
      expect(find.text(texts.dataFolderInUse), findsOneWidget);

      inUse = false;
      await tester.tap(find.text(texts.retry));
      await tester.pumpAndSettle();
      expect(find.text(texts.noItems), findsOneWidget);
    });

    testWidgets('does not try twice at the same time', (tester) async {
      var attempts = 0;
      await start(tester, () {
        attempts++;
        return attempts == 1
            ? throw const DataFolderException(DataFolderProblem.inUse, '')
            : Completer<MediaLibrary>().future;
      });

      await tester.tap(find.text(texts.retry));
      await tester.tap(find.text(texts.retry));
      await tester.pumpAndSettle();

      expect(attempts, 2);
    });

    testWidgets('quits', (tester) async {
      var quits = 0;
      await start(
        tester,
        () => throw const DataFolderException(DataFolderProblem.inUse, ''),
        quit: () => quits++,
      );

      await tester.tap(find.text(texts.quit));

      expect(quits, 1);
    });
  });
}
