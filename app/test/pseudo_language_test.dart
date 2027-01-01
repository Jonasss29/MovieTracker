import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/app.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/main_window/item_row.dart';
import 'package:movietracker/main_window/list_filters.dart';
import 'package:movietracker/main_window/media_tab.dart';
import 'package:movietracker/start/start_error_screen.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker/widgets/pressable.dart';
import 'package:movietracker_core/movietracker_core.dart';

import 'fake_library.dart';
import 'fake_window.dart';
import 'packed_font.dart';
import 'pseudo_language.dart';

const _sizes = {
  'a normal window': (Size(1280, 800), 1.0),
  'a medium window': (Size(600, 600), 1.0),
  'a normal window with 200 % text': (Size(1280, 800), 2.0),
  'the smallest window with 200 % text': (Size(400, 560), 2.0),
};

final _startErrors = <String, Object>{
  for (final problem in DataFolderProblem.values)
    'data folder ${problem.name}': DataFolderException(problem, '/some/folder'),
  for (final problem in StorageProblem.values)
    'storage ${problem.name}': StorageException(problem, code: 14),
  'storage newerVersion with its version': const StorageException(
    StorageProblem.newerVersion,
    writtenBy: '1.2.3',
  ),
  'locked': const WrongSecretException(),
  'unexpected': StateError('broken'),
};

void main() {
  setUpAll(loadPackedFont);

  Future<void> start(
    WidgetTester tester,
    (Size, double) window,
    Future<MediaLibrary> Function() openLibrary,
  ) async {
    final (size, textScale) = window;
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MovieTrackerApp(
        openLibrary: openLibrary,
        window: FakeWindow(),
        quit: () {},
        texts: const PseudoLanguage(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('finds texts that do not come from the ARB files', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Tooltip(message: 'Salt', child: Text('Border')),
      ),
    );

    expect(
      () => expectOnlyPseudoLanguage(tester, content: {'Salt'}),
      throwsA(isA<TestFailure>()),
    );
    expect(
      () => expectOnlyPseudoLanguage(tester, content: {'Border'}),
      throwsA(isA<TestFailure>()),
    );
    expectOnlyPseudoLanguage(tester, content: {'Salt', 'Border'});
  });

  for (final MapEntry(key: name, value: window) in _sizes.entries) {
    group(name, () {
      for (final MapEntry(key: problem, value: error) in _startErrors.entries) {
        testWidgets('has room for the error: $problem', (tester) async {
          await start(tester, window, () async => throw error);

          expect(find.byType(StartErrorScreen), findsOneWidget);
          expectOnlyPseudoLanguage(tester, content: {'/some/folder'});
          // Everything can be reached, even if it has to scroll.
          await tester.ensureVisible(find.byType(FilledButton).last);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('has room for an empty list', (tester) async {
        await start(tester, window, () async => FakeLibrary());

        expectOnlyPseudoLanguage(tester);
        await tester.ensureVisible(find.byType(PrimaryButton).last);
        expect(tester.takeException(), isNull);
      });

      testWidgets('has room for every tab without entries', (tester) async {
        // In no tab at first, because movies cannot wait for episodes.
        await start(
          tester,
          window,
          () async =>
              FakeLibrary(['Salt Border'], MediaStatus.awaitingEpisodes),
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        for (final _ in MediaTab.values) {
          await tester.pumpAndSettle();
          expectOnlyPseudoLanguage(tester, content: {'Salt Border'});
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        }
      });

      testWidgets('has room for the list of all tabs', (tester) async {
        await start(tester, window, () async => FakeLibrary(['Salt Border']));
        final arrow = find.byWidgetPredicate(
          (widget) => widget is GlyphButton && widget.glyph == Glyph.down,
        );
        if (arrow.evaluate().isEmpty) return;

        await tester.tap(arrow);
        await tester.pumpAndSettle();

        expectOnlyPseudoLanguage(tester, content: {'Salt Border'});
      });

      group('with entries that have every value', () {
        const title = 'Salt Border and the Night Ferry';
        const note = 'a note that is a little longer than the others';
        const tags = ['a tag with a very long name of 50 characters, yes', 'b'];
        final content = {title, note, tags.join(', '), ...tags};

        FakeLibrary library() {
          final library = FakeLibrary();
          for (final status in MediaStatus.values) {
            for (final day in [29, 28, 22, 2]) {
              library.add(
                title,
                type: MediaType.series,
                status: status,
                year: 2026,
                season: 12,
                episode: 124,
                positionSeconds: 359999,
                ratingTenths: 100,
                favorite: true,
                note: note,
                lastWatchedOn: Day(2026, 12, day),
                releaseDate: ReleaseDate(2027, 9, day < 10 ? null : day),
                tags: tags,
              );
            }
          }
          return library;
        }

        Finder buttonWith(String text) => find.ancestor(
          of: find.textContaining(text),
          matching: find.byType(Pressable),
        );

        testWidgets('has room for them in every tab', (tester) async {
          await start(tester, window, () async => library());

          await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
          for (final _ in MediaTab.values) {
            await tester.pumpAndSettle();
            expect(find.byType(ItemRow), findsWidgets);
            expectOnlyPseudoLanguage(tester, content: content);
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          }
        });

        testWidgets('has room for the menus and for filters without a result', (
          tester,
        ) async {
          await start(
            tester,
            window,
            () async =>
                library()..add('Fog Island', tags: ['only for a movie']),
          );
          final movie = {...content, 'Fog Island', 'only for a movie'};

          await tester.tap(buttonWith('Ållé Tågs').last);
          await tester.pumpAndSettle();
          expectOnlyPseudoLanguage(tester, content: movie);
          await tester.tap(find.text('only for a movie').last);
          await tester.pumpAndSettle();
          expectOnlyPseudoLanguage(tester, content: movie);

          // All filters at once.
          await tester.tap(
            find.byWidgetPredicate(
              (widget) => widget is GlyphButton && widget.glyph == Glyph.star,
            ),
          );
          await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
          await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
          await tester.pumpAndSettle();
          expectOnlyPseudoLanguage(tester, content: movie);
          await tester.ensureVisible(find.byType(PrimaryButton).last);

          final order = find.byType(SortChoice);
          if (order.evaluate().isEmpty) return;
          await tester.tap(order);
          await tester.pumpAndSettle();
          expectOnlyPseudoLanguage(tester, content: movie);
        });
      });

      testWidgets('has room for long titles', (tester) async {
        final titles = {
          'x' * 300,
          'Salt Border ' * 25,
          '映画 🎬',
          for (var i = 0; i < 100; i++) '$i',
        };

        await start(tester, window, () async => FakeLibrary(titles));

        expectOnlyPseudoLanguage(tester, content: titles);
        await tester.scrollUntilVisible(
          find.text('x' * 300),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        expectOnlyPseudoLanguage(tester, content: titles);
      });

      for (final MapEntry(key: problem, value: (title, error)) in {
        'a missing title': ('', null),
        'a title that is too long': ('x' * 301, null),
        'a title that is not saved': (
          'Salt Border',
          const StorageException(StorageProblem.diskFull),
        ),
      }.entries) {
        testWidgets('has room for $problem', (tester) async {
          await start(
            tester,
            window,
            () async => FakeLibrary()..saveError = error,
          );
          await tester.ensureVisible(find.byType(PrimaryButton).last);
          await tester.tap(find.byType(PrimaryButton).last);
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField), title);
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();

          expectOnlyPseudoLanguage(tester, content: {title});
          final field = tester.widget<TextField>(find.byType(TextField));
          expect(field.decoration!.errorText, startsWith('['));
        });
      }

      testWidgets('has room for a list that cannot be read', (tester) async {
        await start(
          tester,
          window,
          () async => FakeLibrary()
            ..readError = const StorageException(StorageProblem.unavailable),
        );

        expectOnlyPseudoLanguage(tester);
      });
    });
  }
}
