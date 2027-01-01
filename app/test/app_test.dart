import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/app.dart';
import 'package:movietracker/app_version.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/l10n/generated/app_localizations_de.dart';
import 'package:movietracker_core/movietracker_core.dart';

import 'fake_library.dart';

void main() {
  final texts = AppLocalizationsDe();

  Future<void> start(
    WidgetTester tester,
    FutureOr<MediaLibrary> Function() openLibrary, {
    VoidCallback? quit,
  }) async {
    await tester.pumpWidget(
      MovieTrackerApp(
        openLibrary: () async => openLibrary(),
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

  group('the provisional list', () {
    final field = find.byType(TextField);

    testWidgets('shows a new title at the top', (tester) async {
      final library = FakeLibrary(['Salt Border']);
      await start(tester, () => library);

      await tester.enterText(field, 'Night Ferry');
      await tester.tap(find.text(texts.series));
      await tester.tap(find.text(texts.addToWatchlist));
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('Night Ferry')).dy,
        lessThan(tester.getTopLeft(find.text('Salt Border')).dy),
      );
      expect(library.items.first.type, MediaType.series);
      expect(library.items.first.status, MediaStatus.watchlist);
    });

    testWidgets('takes one title after the other with Enter', (tester) async {
      final library = FakeLibrary();
      await start(tester, () => library);

      for (final title in ['Salt Border', 'Night Ferry']) {
        // Without tapping the field, so it has to keep the focus.
        tester.testTextInput.enterText(title);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }

      expect(
        [for (final item in library.items) item.title],
        ['Night Ferry', 'Salt Border'],
      );
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    });

    testWidgets('keeps a title that could not be saved', (tester) async {
      final library = FakeLibrary()
        ..saveError = const StorageException(StorageProblem.diskFull);
      await start(tester, () => library);

      await tester.enterText(field, 'Salt Border');
      await tester.tap(find.text(texts.addToWatchlist));
      await tester.pumpAndSettle();
      expect(find.text(texts.titleNotSaved(texts.diskFull)), findsOneWidget);
      expect(tester.widget<TextField>(field).controller!.text, 'Salt Border');

      library.saveError = null;
      await tester.tap(find.text(texts.addToWatchlist));
      await tester.pumpAndSettle();
      expect(find.text(texts.titleNotSaved(texts.diskFull)), findsNothing);
      expect(library.items.single.title, 'Salt Border');
    });

    testWidgets('explains an unexpected error without its text', (
      tester,
    ) async {
      final library = FakeLibrary()..saveError = StateError('Salt Border');
      await start(tester, () => library);

      await tester.enterText(field, 'Night Ferry');
      await tester.tap(find.text(texts.addToWatchlist));
      await tester.pumpAndSettle();
      expect(
        find.text(texts.titleNotSaved(texts.unexpectedError)),
        findsOneWidget,
      );
      expect(find.textContaining('Salt Border'), findsNothing);

      library.saveError = null;
      await tester.tap(find.text(texts.addToWatchlist));
      await tester.pumpAndSettle();
      expect(library.items.single.title, 'Night Ferry');
    });
  });
}
