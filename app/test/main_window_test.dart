import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker_core/movietracker_core.dart';

import 'fake_library.dart';
import 'packed_font.dart';
import 'window_steps.dart';

void main() {
  setUpAll(loadPackedFont);

  FakeLibrary mixedLibrary() => FakeLibrary()
    ..add('Salt Border')
    ..add('Night Ferry', type: MediaType.series)
    ..add('Echo Harbour', status: MediaStatus.watchlist)
    ..add(
      'Diode Street',
      type: MediaType.series,
      status: MediaStatus.awaitingEpisodes,
    );

  group('tabs', () {
    testWidgets('start with what the user is watching', (tester) async {
      await startApp(tester, mixedLibrary());

      expect(isSelected(tester, tabNamed(texts.statusWatching, 2)), isTrue);
      expect(find.text('Salt Border'), findsOneWidget);
      expect(find.text('Echo Harbour'), findsNothing);
      for (final (label, count) in [
        (texts.tabAll, 4),
        (texts.statusWatchlist, 1),
        (texts.statusAwaitingEpisodes, 1),
        (texts.statusPaused, 0),
        (texts.statusWatched, 0),
        (texts.statusDropped, 0),
      ]) {
        expect(tabNamed(label, count), findsOneWidget);
      }
    });

    testWidgets('change with a click', (tester) async {
      await startApp(tester, mixedLibrary());

      await tester.tap(tabNamed(texts.statusWatchlist, 1));
      await tester.pumpAndSettle();

      expect(isSelected(tester, tabNamed(texts.statusWatchlist, 1)), isTrue);
      expect(isSelected(tester, tabNamed(texts.statusWatching, 2)), isFalse);
      expect(find.text('Echo Harbour'), findsOneWidget);
      expect(find.text('Salt Border'), findsNothing);
    });

    testWidgets('change with the arrow keys, up to the last one', (
      tester,
    ) async {
      await startApp(tester, mixedLibrary());

      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(isSelected(tester, tabNamed(texts.statusWatchlist, 1)), isTrue);

      for (var i = 0; i < 9; i++) {
        await press(tester, LogicalKeyboardKey.arrowLeft);
      }
      expect(isSelected(tester, tabNamed(texts.tabAll, 4)), isTrue);
      for (var i = 0; i < 9; i++) {
        await press(tester, LogicalKeyboardKey.arrowRight);
      }
      expect(isSelected(tester, tabNamed(texts.statusDropped, 0)), isTrue);
    });

    testWidgets('change with the mouse wheel, one at a time', (tester) async {
      await startApp(tester, mixedLibrary());
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      Future<void> turn(double distance, int milliseconds) async {
        pointer.hover(tester.getCenter(tabNamed(texts.tabAll, 4)));
        await tester.sendEventToBinding(
          pointer.scroll(
            Offset(0, distance),
            timeStamp: Duration(milliseconds: milliseconds),
          ),
        );
        await tester.pumpAndSettle();
      }

      await turn(100, 1000);
      // Part of the same movement.
      await turn(100, 1050);
      expect(isSelected(tester, tabNamed(texts.statusWatchlist, 1)), isTrue);

      await turn(-100, 2000);
      expect(isSelected(tester, tabNamed(texts.statusWatching, 2)), isTrue);
    });

    testWidgets('change with a swipe in a narrow window', (tester) async {
      await startApp(tester, mixedLibrary(), size: narrowWindow);

      await tester.fling(find.text('Salt Border'), const Offset(-200, 0), 800);
      await tester.pumpAndSettle();

      expect(find.text('Echo Harbour'), findsOneWidget);
    });

    testWidgets('are all in a list if they do not fit', (tester) async {
      await startApp(tester, mixedLibrary(), size: narrowWindow);

      await tester.tap(named(texts.allTabs));
      await tester.pumpAndSettle();
      await tester.tap(named('${texts.statusAwaitingEpisodes}, 1').last);
      await tester.pumpAndSettle();

      expect(find.text('Diode Street'), findsOneWidget);
      // The tab itself has come into view.
      final selected = tester.getRect(find.text(texts.tabAwaitingShort));
      expect(selected.left, greaterThanOrEqualTo(0));
      expect(selected.right, lessThan(420 - 52));
    });

    testWidgets('keep the selected one in view when the window changes', (
      tester,
    ) async {
      final library = FakeLibrary([for (var i = 0; i < 100; i++) 'Title $i']);
      // Under Linux the window gets its size only after the first frame.
      await startApp(tester, library, size: const Size(300, 700));
      tester.view.physicalSize = narrowWindow;
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text(texts.tabAll)).left, greaterThan(0));

      tester.view.physicalSize = const Size(630, 700);
      await tester.pumpAndSettle();
      for (var i = 0; i < 9; i++) {
        await press(tester, LogicalKeyboardKey.arrowRight);
      }
      tester.view.physicalSize = narrowWindow;
      await tester.pumpAndSettle();
      final selected = tester.getRect(find.text(texts.statusDropped));
      expect(selected.left, greaterThanOrEqualTo(0));
      expect(selected.right, lessThan(420 - 52));
    });

    testWidgets('need no list if they fit', (tester) async {
      await startApp(tester, mixedLibrary());

      expect(named(texts.allTabs), findsNothing);
    });

    testWidgets('remember how far they were scrolled', (tester) async {
      final library = FakeLibrary([for (var i = 0; i < 200; i++) 'Title $i']);
      for (var i = 0; i < 100; i++) {
        library.add('Later $i', status: MediaStatus.watchlist);
      }
      await startApp(tester, library);
      final list = find.byType(ListView);
      double offset() =>
          tester.widget<ListView>(list).controller!.position.pixels;

      await tester.drag(list, const Offset(0, -3000));
      await tester.pumpAndSettle();
      final before = offset();
      expect(before, greaterThan(1000));

      await tester.tap(tabNamed(texts.statusWatchlist, 100));
      // Right away, not one frame later.
      await tester.pump();
      expect(offset(), 0);
      expect(find.text('Later 0'), findsOneWidget);

      await tester.tap(tabNamed(texts.statusWatching, 200));
      await tester.pump();
      expect(offset(), before);

      // A click on the current tab leads back to the top.
      await tester.tap(tabNamed(texts.statusWatching, 200));
      await tester.pumpAndSettle();
      expect(offset(), 0);
    });
  });

  group('the switch between movies and series', () {
    testWidgets('counts for the list and all tabs', (tester) async {
      await startApp(tester, mixedLibrary());

      await tester.tap(named(texts.seriesPlural));
      await tester.pumpAndSettle();

      expect(isSelected(tester, named(texts.seriesPlural)), isTrue);
      expect(find.text('Night Ferry'), findsOneWidget);
      expect(find.text('Salt Border'), findsNothing);
      expect(tabNamed(texts.tabAll, 2), findsOneWidget);
      expect(tabNamed(texts.statusWatchlist, 0), findsOneWidget);
    });

    testWidgets('has keys and goes back from a tab that movies lack', (
      tester,
    ) async {
      await startApp(tester, mixedLibrary());
      await tester.tap(tabNamed(texts.statusAwaitingEpisodes, 1));
      await tester.pumpAndSettle();

      await press(tester, LogicalKeyboardKey.digit2, control: true);
      expect(isSelected(tester, named(texts.movies)), isTrue);
      expect(named(RegExp(texts.statusAwaitingEpisodes)), findsNothing);
      expect(isSelected(tester, tabNamed(texts.statusWatching, 1)), isTrue);

      await press(tester, LogicalKeyboardKey.digit3, control: true);
      expect(isSelected(tester, named(texts.seriesPlural)), isTrue);
      await press(tester, LogicalKeyboardKey.digit1, control: true);
      expect(isSelected(tester, named(texts.both)), isTrue);
      expect(tabNamed(texts.statusAwaitingEpisodes, 1), findsOneWidget);
    });
  });

  group('without entries', () {
    testWidgets('offers to add the first title', (tester) async {
      final library = FakeLibrary();
      await startApp(tester, library);
      expect(find.text(texts.noItems), findsOneWidget);

      await tester.tap(find.text(texts.addFirstTitle));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Salt Border');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(library.items.single.title, 'Salt Border');
      expect(find.byType(TextField), findsNothing);
      // It is in another tab, so this one says what belongs here.
      expect(find.text(texts.tabWatchingEmpty), findsOneWidget);
      expect(tabNamed(texts.statusWatchlist, 1), findsOneWidget);
    });

    testWidgets('says why if they cannot be read', (tester) async {
      await startApp(
        tester,
        FakeLibrary()
          ..readError = const StorageException(StorageProblem.unavailable),
      );

      expect(find.text(texts.listNotRead), findsOneWidget);
      expect(find.text(texts.dataFolderUnavailable), findsOneWidget);
    });
  });

  testWidgets('the Tab key finishes one area before the next one', (
    tester,
  ) async {
    await startApp(tester, mixedLibrary());
    final order = <String>[];
    for (var i = 0; i < 17; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = tester.getSemantics(
        find.byElementPredicate(
          (element) => element == FocusManager.instance.primaryFocus!.context,
        ),
      );
      order.add(focused.label);
      // Screen readers have to know it, too.
      expect(focused.flagsCollection.isFocused.toBoolOrNull(), isTrue);
    }

    expect(order, [
      texts.both,
      texts.movies,
      texts.seriesPlural,
      '${texts.filterByTag}, ${texts.allTags}',
      texts.onlyFavorites,
      texts.newTitle,
      '${texts.tabAll}, 4',
      '${texts.statusWatching}, 2',
      '${texts.statusWatchlist}, 1',
      '${texts.statusAwaitingEpisodes}, 1',
      '${texts.statusPaused}, 0',
      '${texts.statusWatched}, 0',
      '${texts.statusDropped}, 0',
      texts.columnTitle,
      texts.columnYear,
      texts.columnLastWatched,
      // The list as a whole.
      '',
    ]);
  });

  testWidgets('everything that can be pressed is large enough', (tester) async {
    for (final (size, smallest) in [
      (wideWindow, 24.0),
      (mediumWindow, 24.0),
      (narrowWindow, 36.0),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await startApp(tester, mixedLibrary(), size: size);
      for (final button in tester.widgetList(find.byType(GestureDetector))) {
        if (button is! GestureDetector || button.onTap == null) continue;
        final area = tester.getSize(find.byWidget(button));
        expect(area.shortestSide, greaterThanOrEqualTo(smallest));
      }
    }
  });

  group('the provisional window for a new title', () {
    final field = find.byType(TextField);

    Future<void> open(WidgetTester tester, FakeLibrary library) async {
      await startApp(tester, library);
      await press(tester, LogicalKeyboardKey.keyN, control: true);
      expect(field, findsOneWidget);
    }

    testWidgets('adds a title to the watchlist', (tester) async {
      final library = mixedLibrary();
      await open(tester, library);

      // Without tapping the field, so it has to have the focus.
      tester.testTextInput.enterText('Fog Island');
      await tester.tap(find.text(texts.series));
      await tester.tap(find.text(texts.addToWatchlist));
      await tester.pumpAndSettle();

      expect(field, findsNothing);
      expect(library.items.first.title, 'Fog Island');
      expect(library.items.first.type, MediaType.series);
      expect(library.items.first.status, MediaStatus.watchlist);
      // The keys work again.
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(find.text('Fog Island'), findsOneWidget);
    });

    testWidgets('closes with Esc', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);

      await press(tester, LogicalKeyboardKey.escape);

      expect(field, findsNothing);
      expect(library.items, isEmpty);
    });

    testWidgets('keeps a title that could not be saved', (tester) async {
      final library = FakeLibrary()
        ..saveError = const StorageException(StorageProblem.diskFull);
      await open(tester, library);

      await tester.enterText(field, 'Salt Border');
      await tester.tap(find.text(texts.addToWatchlist));
      await tester.pumpAndSettle();
      expect(find.text(texts.titleNotSaved(texts.diskFull)), findsOneWidget);
      expect(tester.widget<TextField>(field).controller!.text, 'Salt Border');

      library.saveError = null;
      await tester.tap(find.text(texts.addToWatchlist));
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect(library.items.single.title, 'Salt Border');
    });

    testWidgets('explains an unexpected error without its text', (
      tester,
    ) async {
      final library = FakeLibrary()..saveError = StateError('Salt Border');
      await open(tester, library);

      await tester.enterText(field, 'Night Ferry');
      await tester.tap(find.text(texts.addToWatchlist));
      await tester.pumpAndSettle();

      expect(
        find.text(texts.titleNotSaved(texts.unexpectedError)),
        findsOneWidget,
      );
      expect(find.textContaining('Salt Border'), findsNothing);
    });
  });
}
