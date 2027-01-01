import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/main_window/item_row.dart';
import 'package:movietracker_core/movietracker_core.dart';

import 'fake_library.dart';
import 'packed_font.dart';
import 'window_steps.dart';

void main() {
  setUpAll(loadPackedFont);

  /// The titles from top to bottom, as far as the list has built them.
  List<String> titles(WidgetTester tester) {
    final rows = [
      for (final element in find.byType(ItemRow).evaluate())
        (
          tester.getTopLeft(find.byWidget(element.widget)).dy,
          (element.widget as ItemRow).entry.item.title,
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, title) in rows) title];
  }

  Finder rowOf(String title) =>
      find.ancestor(of: find.text(title), matching: find.byType(ItemRow));

  Finder inRow(String title, String text) =>
      find.descendant(of: rowOf(title), matching: find.text(text));

  /// The title of the selected row, if it can be seen completely.
  String? selected(WidgetTester tester) {
    for (final row in tester.widgetList<ItemRow>(find.byType(ItemRow))) {
      if (!row.isSelected) continue;
      final box = tester.getRect(find.byWidget(row));
      final list = tester.getRect(find.byType(ListView));
      if (box.top >= list.top && box.bottom <= list.bottom) {
        return row.entry.item.title;
      }
    }
    return null;
  }

  double offset(WidgetTester tester) => tester
      .widget<ListView>(find.byType(ListView))
      .controller!
      .position
      .pixels;

  Finder column(String label) => find.descendant(
    of: find.byWidgetPredicate((widget) => widget is Tooltip),
    matching: find.text(label),
  );

  /// Opens the menu behind the button that shows [current].
  Future<void> choose(
    WidgetTester tester,
    String name,
    String current,
    String wanted,
  ) async {
    await tap(tester, named('$name, $current'));
    await tap(tester, named(wanted).last);
  }

  FakeLibrary fullLibrary() => FakeLibrary()
    ..add(
      'Night Ferry',
      type: MediaType.series,
      year: 2019,
      season: 2,
      episode: 4,
      positionSeconds: 2830,
      favorite: true,
      note: 'with subtitles',
      link: 'https://stream.example/night-ferry',
      lastWatchedOn: Day(2026, 12, 28),
      updatedAt: DateTime(2026, 12, 29, 12),
    )
    ..add(
      'Echo Harbour',
      status: MediaStatus.watchlist,
      year: 2027,
      statusChangedAt: DateTime(2026, 12, 20),
      tags: ['Thriller', 'Kurz'],
      updatedAt: DateTime(2026, 12, 28),
    )
    ..add(
      'Diode Street',
      type: MediaType.series,
      status: MediaStatus.awaitingEpisodes,
      year: 2021,
      season: 4,
      episode: 1,
      ratingTenths: 85,
      releaseDate: ReleaseDate(2027, 3),
      updatedAt: DateTime(2026, 12, 27),
    )
    ..add(
      'Fog Island',
      status: MediaStatus.paused,
      positionSeconds: 59,
      statusChangedAt: DateTime(2026, 11, 29),
      updatedAt: DateTime(2026, 12, 26),
    )
    ..add(
      'Salt Border',
      status: MediaStatus.watched,
      year: 1987,
      ratingTenths: 100,
      lastWatchedOn: Day(2026, 3, 12),
      updatedAt: DateTime(2026, 12, 25),
    )
    ..add(
      'Copper Garden',
      type: MediaType.series,
      status: MediaStatus.dropped,
      season: 1,
      episode: 9,
      ratingTenths: 0,
      lastWatchedOn: Day(2024, 12, 29),
      updatedAt: DateTime(2026, 12, 24),
    );

  final tabs = [
    (texts.statusWatching, 'Night Ferry'),
    (texts.statusWatchlist, 'Echo Harbour'),
    (texts.statusAwaitingEpisodes, 'Diode Street'),
    (texts.statusPaused, 'Fog Island'),
    (texts.statusWatched, 'Salt Border'),
    (texts.statusDropped, 'Copper Garden'),
  ];

  group('a wide window', () {
    testWidgets('has the columns of every tab', (tester) async {
      await startApp(tester, fullLibrary());

      final values = [
        ['2019', 'S2 F4 · 0:47:10', 'gestern'],
        ['2027', 'Thriller, Kurz', 'vor 9 Tagen'],
        ['2021', 'Staffel 4', 'März 2027', '8,5'],
        ['0:00:59', 'vor 4 Wochen'],
        ['1987', '10,0', '12.03.2026'],
        ['S1 F9', '0,0', 'vor 2 Jahren'],
      ];
      final names = [
        [texts.columnYear, texts.columnProgress, texts.columnLastWatched],
        [texts.columnYear, texts.columnTags, texts.columnNoted],
        [
          texts.columnYear,
          texts.columnAwaited,
          texts.columnReleaseDate,
          texts.columnRating,
        ],
        [texts.columnYear, texts.columnProgress, texts.columnPaused],
        [texts.columnYear, texts.columnRating, texts.columnWatchedOn],
        [
          texts.columnYear,
          texts.columnProgress,
          texts.columnRating,
          texts.columnLastWatched,
        ],
      ];
      for (final (index, (tab, title)) in tabs.indexed) {
        await tap(tester, tabNamed(tab, 1));
        expect(titles(tester), [title]);
        for (final value in values[index]) {
          expect(inRow(title, value), findsOneWidget, reason: value);
        }
        for (final name in names[index]) {
          expect(find.text(name), findsWidgets, reason: name);
        }
      }
    });

    testWidgets('shows the status next to everything in the first tab', (
      tester,
    ) async {
      await startApp(tester, fullLibrary());
      await tap(tester, tabNamed(texts.tabAll, 6));

      // The last change first.
      expect(titles(tester), [for (final (_, title) in tabs) title]);
      for (final (status, title) in tabs) {
        expect(inRow(title, status), findsOneWidget);
      }
      expect(inRow('Night Ferry', 'heute'), findsOneWidget);
    });

    testWidgets('has values right below the names of their columns', (
      tester,
    ) async {
      await startApp(tester, fullLibrary());

      for (final (name, value) in [
        (texts.columnTitle, 'Night Ferry'),
        (texts.columnYear, '2019'),
        (texts.columnProgress, 'S2 F4 · 0:47:10'),
        (texts.columnLastWatched, 'gestern'),
      ]) {
        expect(
          tester.getTopLeft(find.text(value)).dx,
          moreOrLessEquals(tester.getTopLeft(find.text(name)).dx),
        );
      }
    });

    testWidgets('gives a long title the room of the note', (tester) async {
      final long = 'Long ' * 40;
      await startApp(
        tester,
        FakeLibrary()
          ..add('Short', note: 'with subtitles')
          ..add(long, note: 'hidden note', favorite: true),
      );

      final note = tester.getRect(find.text('with subtitles'));
      expect(note.left, tester.getRect(find.text('Short')).right + 12);
      expect(tester.getSize(find.text('hidden note')).width, 0);
      expect(tester.getSize(find.text(long)).width, greaterThan(400));
    });
  });

  testWidgets('a medium window has the year next to the title', (tester) async {
    await startApp(tester, fullLibrary(), size: mediumWindow);

    expect(find.text(texts.columnYear), findsNothing);
    final title = tester.getRect(find.text('Night Ferry'));
    expect(tester.getRect(find.text('2019')).left, title.right + 7);

    await tap(tester, tabNamed(texts.tabAll, 6));
    expect(find.text(texts.columnUpdated), findsNothing);
    expect(inRow('Salt Border', texts.statusWatched), findsOneWidget);
  });

  testWidgets('a narrow window has everything below the title', (tester) async {
    await startApp(tester, fullLibrary(), size: narrowWindow);

    expect(find.text(texts.columnTitle), findsNothing);
    for (final (index, line) in [
      'S2 F4 · 0:47:10 · gestern · 2019 · with subtitles',
      'Thriller, Kurz · vor 9 Tagen · 2027',
      'Staffel 4 · März 2027 · Note 8,5 · 2021',
      '0:00:59 · vor 4 Wochen',
      'Note 10,0 · 12.03.2026 · 1987',
      'S1 F9 · Note 0,0 · vor 2 Jahren',
    ].indexed) {
      final (_, title) = tabs[index];
      expect(inRow(title, line), findsOneWidget, reason: line);
      expect(
        tester.getTopLeft(find.text(line)).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.text(title)).dy),
      );
      await press(tester, LogicalKeyboardKey.arrowRight);
    }
  });

  testWidgets('a screen reader gets everything, but never the link', (
    tester,
  ) async {
    for (final size in [wideWindow, mediumWindow, narrowWindow]) {
      await tester.pumpWidget(const SizedBox());
      await startApp(tester, fullLibrary(), size: size);

      final label = tester.getSemantics(rowOf('Night Ferry')).label;
      for (final part in [
        'Night Ferry, ${texts.series}, ${texts.favorite}',
        '2019',
        '${texts.columnProgress} S2 F4 · 0:47:10',
        '${texts.columnLastWatched} gestern',
        'with subtitles',
      ]) {
        expect(label, contains(part));
      }
      expect(named(RegExp('stream')), findsNothing);
      expect(find.textContaining('stream'), findsNothing);
      for (final tooltip in tester.widgetList<Tooltip>(find.byType(Tooltip))) {
        expect(tooltip.message, isNot(contains('stream')));
      }
    }
  });

  group('sorting', () {
    FakeLibrary library() => FakeLibrary()
      ..add('B', year: 2001, lastWatchedOn: Day(2026, 12, 3))
      ..add('Ä', lastWatchedOn: Day(2026, 12, 2))
      ..add('C', year: 2020, lastWatchedOn: Day(2026, 12, 1));

    testWidgets('follows a click on a column and goes back with another', (
      tester,
    ) async {
      await startApp(tester, library());
      expect(titles(tester), ['B', 'Ä', 'C']);
      expect(isSelected(tester, named(texts.columnLastWatched)), isTrue);

      await tap(tester, column(texts.columnYear));
      expect(titles(tester), ['C', 'B', 'Ä']);
      expect(isSelected(tester, named(texts.columnYear)), isTrue);
      expect(isSelected(tester, named(texts.columnLastWatched)), isFalse);

      await tap(tester, column(texts.columnTitle));
      expect(titles(tester), ['Ä', 'B', 'C']);

      await tap(tester, column(texts.columnTitle));
      expect(titles(tester), ['B', 'Ä', 'C']);
      // The column of the tab itself has no other order to go back to.
      await tap(tester, column(texts.columnLastWatched));
      expect(titles(tester), ['B', 'Ä', 'C']);
    });

    testWidgets('has a menu in a narrow window', (tester) async {
      await startApp(tester, library(), size: narrowWindow);

      await choose(
        tester,
        texts.sortBy,
        texts.sortLastWatched,
        texts.columnYear,
      );
      expect(titles(tester), ['C', 'B', 'Ä']);

      await tap(tester, named('${texts.sortBy}, ${texts.columnYear}'));
      for (final name in [
        texts.columnTitle,
        texts.columnYear,
        texts.columnRating,
        texts.sortLastWatched,
        texts.sortUpdated,
        texts.sortStatusChanged,
        texts.columnReleaseDate,
      ]) {
        expect(named(name), findsOneWidget);
      }
    });

    testWidgets('has a name of its own for the watchlist', (tester) async {
      await startApp(
        tester,
        FakeLibrary(['Salt Border'], MediaStatus.watchlist),
        size: narrowWindow,
      );
      await press(tester, LogicalKeyboardKey.arrowRight);

      expect(named('${texts.sortBy}, ${texts.sortNoted}'), findsOneWidget);
    });
  });

  group('the order stays', () {
    FakeLibrary library() => FakeLibrary()
      ..add('A', lastWatchedOn: Day(2026, 12, 3))
      ..add('B', lastWatchedOn: Day(2026, 12, 2))
      ..add('C', lastWatchedOn: Day(2026, 12, 1));

    testWidgets('while entries change, until the tab does', (tester) async {
      final entries = library();
      await startApp(tester, entries);

      entries.change(
        'C',
        (item) => item.copyWith(lastWatchedOn: () => entries.today),
      );
      await tester.pumpAndSettle();
      expect(titles(tester), ['A', 'B', 'C']);
      expect(inRow('C', 'heute'), findsOneWidget);

      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(titles(tester), ['C', 'A', 'B']);
    });

    testWidgets('and new entries are at the top', (tester) async {
      final entries = library();
      await startApp(tester, entries);

      entries.add('Z', lastWatchedOn: Day(1999, 1, 1));
      await tester.pumpAndSettle();

      expect(titles(tester), ['Z', 'A', 'B', 'C']);
      expect(selected(tester), 'A');
    });

    testWidgets('and the next entry is selected if one leaves the tab', (
      tester,
    ) async {
      final entries = library();
      await startApp(tester, entries);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(selected(tester), 'B');

      for (final (gone, next) in [('B', 'C'), ('C', 'A')]) {
        entries.change(
          gone,
          (item) => item.copyWith(status: MediaStatus.paused),
        );
        await tester.pumpAndSettle();
        expect(selected(tester), next);
      }
    });
  });

  group('the filter', () {
    FakeLibrary library() => FakeLibrary()
      ..add('Salt Border', tags: ['Thriller', 'älter'])
      ..add('Night Ferry', type: MediaType.series, tags: ['Thriller'])
      ..add('Fog Island', favorite: true, tags: ['Kurz'])
      ..add('Echo Harbour', status: MediaStatus.watchlist, tags: ['Thriller']);

    testWidgets('for a tag counts for the list and all tabs', (tester) async {
      await startApp(tester, library());

      await tap(tester, named('${texts.filterByTag}, ${texts.allTags}'));
      final menu = [
        for (final name in [texts.allTags, 'älter', 'Kurz', 'Thriller'])
          tester.getTopLeft(named(name).last).dy,
      ];
      expect(menu, [...menu]..sort());
      await tap(tester, named('Thriller'));

      expect(titles(tester), ['Night Ferry', 'Salt Border']);
      expect(tabNamed(texts.tabAll, 3), findsOneWidget);
      expect(tabNamed(texts.statusWatchlist, 1), findsOneWidget);

      // It stays when the tab changes.
      await tap(tester, tabNamed(texts.statusWatchlist, 1));
      await tap(tester, tabNamed(texts.statusWatching, 2));
      await choose(tester, texts.filterByTag, 'Thriller', texts.allTags);
      expect(titles(tester), ['Fog Island', 'Night Ferry', 'Salt Border']);
    });

    testWidgets('for favorites can be switched on and off', (tester) async {
      await startApp(tester, library());
      final button = named(texts.onlyFavorites);
      bool? isOn() =>
          tester.getSemantics(button).flagsCollection.isToggled.toBoolOrNull();
      expect(isOn(), isFalse);

      await tap(tester, button);
      expect(isOn(), isTrue);
      expect(titles(tester), ['Fog Island']);

      await tap(tester, button);
      expect(titles(tester), hasLength(3));
    });

    testWidgets('works in a narrow window, too', (tester) async {
      await startApp(tester, library(), size: narrowWindow);

      await choose(tester, texts.filterByTag, texts.allTags, 'Thriller');
      expect(titles(tester), ['Night Ferry', 'Salt Border']);

      await tap(tester, named(texts.onlyFavorites));
      expect(find.text(texts.noMatches), findsOneWidget);
    });

    testWidgets('says why there is nothing and goes away with a click', (
      tester,
    ) async {
      await startApp(tester, library());
      await choose(tester, texts.filterByTag, texts.allTags, 'Thriller');
      await tap(tester, named(texts.onlyFavorites));
      await press(tester, LogicalKeyboardKey.digit2, control: true);

      expect(find.text(texts.noMatches), findsOneWidget);
      expect(
        find.text(
          'Gerade gefiltert nach: Filme, Tag „Thriller“, '
          'Nur Favoriten.',
        ),
        findsOneWidget,
      );

      await tap(tester, find.text(texts.clearFilters));
      expect(titles(tester), hasLength(3));
      expect(isSelected(tester, named(texts.both)), isTrue);
    });

    testWidgets('does not get the blame for an empty tab', (tester) async {
      await startApp(tester, library());
      await tap(tester, named(texts.onlyFavorites));

      await tap(tester, tabNamed(texts.statusPaused, 0));

      expect(find.text(texts.tabPausedEmpty), findsOneWidget);
    });
  });

  group('the selection', () {
    FakeLibrary library(int count) => FakeLibrary([
      for (var i = 0; i < count; i++) 'Title ${'$i'.padLeft(4, '0')}',
    ]);

    testWidgets('begins at the top and moves with the keys', (tester) async {
      await startApp(tester, library(300));
      expect(selected(tester), 'Title 0000');

      for (final (key, expected) in [
        (LogicalKeyboardKey.arrowUp, 'Title 0000'),
        (LogicalKeyboardKey.arrowDown, 'Title 0001'),
        (LogicalKeyboardKey.arrowDown, 'Title 0002'),
        (LogicalKeyboardKey.arrowUp, 'Title 0001'),
        (LogicalKeyboardKey.end, 'Title 0299'),
        (LogicalKeyboardKey.arrowDown, 'Title 0299'),
        (LogicalKeyboardKey.arrowUp, 'Title 0298'),
        (LogicalKeyboardKey.home, 'Title 0000'),
      ]) {
        await press(tester, key);
        expect(selected(tester), expected);
      }
    });

    testWidgets('moves by a page that still shows a row of the last one', (
      tester,
    ) async {
      for (final size in [wideWindow, narrowWindow]) {
        await tester.pumpWidget(const SizedBox());
        await startApp(tester, library(300), size: size);
        final row = tester.getSize(find.byType(ItemRow).first).height + 1;
        final rows = tester.getSize(find.byType(ListView)).height ~/ row;

        await press(tester, LogicalKeyboardKey.pageDown);
        await press(tester, LogicalKeyboardKey.pageDown);
        final expected = '${2 * (rows - 1)}'.padLeft(4, '0');
        expect(selected(tester), 'Title $expected');

        await press(tester, LogicalKeyboardKey.pageUp);
        await press(tester, LogicalKeyboardKey.pageUp);
        expect(selected(tester), 'Title 0000');
      }
    });

    testWidgets('comes back into view with the next key', (tester) async {
      await startApp(tester, library(300));
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(selected(tester), isNull);

      await press(tester, LogicalKeyboardKey.arrowDown);

      expect(selected(tester), 'Title 0001');
    });

    testWidgets('follows a click and takes the focus from a button', (
      tester,
    ) async {
      await startApp(tester, library(3));
      // The favorites have the focus now.
      for (var i = 0; i < 5; i++) {
        await press(tester, LogicalKeyboardKey.tab);
      }
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.text(texts.noMatches), findsOneWidget);
      await press(tester, LogicalKeyboardKey.enter);

      await tap(tester, find.text('Title 0001'));
      expect(selected(tester), 'Title 0001');
      await press(tester, LogicalKeyboardKey.enter);

      expect(find.text(texts.noMatches), findsNothing);
    });

    testWidgets('goes back to the top with another filter or order', (
      tester,
    ) async {
      await startApp(tester, library(300));
      for (final change in [
        () => press(tester, LogicalKeyboardKey.digit2, control: true),
        () => tap(tester, column(texts.columnTitle)),
      ]) {
        await press(tester, LogicalKeyboardKey.end);
        expect(offset(tester), greaterThan(1000));

        await change();

        expect(offset(tester), 0);
        expect(selected(tester), 'Title 0000');
      }
    });

    testWidgets('stays in every tab together with order and position', (
      tester,
    ) async {
      final entries = library(300);
      for (final title in ['X', 'Y', 'Z']) {
        entries.add(title, status: MediaStatus.watchlist);
      }
      await startApp(tester, entries);
      await tap(tester, column(texts.columnTitle));
      await press(tester, LogicalKeyboardKey.end);
      final before = offset(tester);

      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(selected(tester), 'Y');
      // Here is no list at all in between.
      await tap(tester, tabNamed(texts.statusPaused, 0));
      expect(find.byType(ListView), findsNothing);

      await tap(tester, tabNamed(texts.statusWatching, 300));
      expect(offset(tester), before);
      expect(selected(tester), 'Title 0299');
      expect(isSelected(tester, named(texts.columnTitle)), isTrue);

      await tap(tester, tabNamed(texts.statusWatchlist, 3));
      expect(selected(tester), 'Y');
    });

    testWidgets('shows the same rows when the window gets narrow', (
      tester,
    ) async {
      await startApp(tester, library(300));
      await press(tester, LogicalKeyboardKey.end);
      for (var i = 0; i < 100; i++) {
        await press(tester, LogicalKeyboardKey.arrowUp);
      }
      expect(selected(tester), 'Title 0199');

      tester.view.physicalSize = narrowWindow;
      await tester.pumpAndSettle();
      expect(selected(tester), 'Title 0199');

      // Also when the list comes back to a tab it has left before.
      await press(tester, LogicalKeyboardKey.arrowLeft);
      tester.view.physicalSize = wideWindow;
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(selected(tester), 'Title 0199');
    });

    testWidgets('reaches the end of 5,000 entries at once', (tester) async {
      await startApp(tester, library(5000));

      await press(tester, LogicalKeyboardKey.end);

      expect(selected(tester), 'Title 4999');
    });

    testWidgets('works with large text in the smallest window', (tester) async {
      final long = 'Long title ' * 20;
      await startApp(
        tester,
        library(50)..add(long, note: 'note', year: 2020),
        size: const Size(400, 560),
        textScale: 2,
      );
      // Two lines and not one.
      expect(tester.getSize(find.text(long)).height, 80);
      final rows = {
        for (final element in find.byType(ItemRow).evaluate())
          element.size!.height,
      };
      expect(rows, hasLength(1));

      await press(tester, LogicalKeyboardKey.end);
      expect(selected(tester), 'Title 0049');
    });
  });

  testWidgets('"today" becomes "yesterday" at midnight', (tester) async {
    final library = FakeLibrary()
      ..add('Salt Border', lastWatchedOn: Day(2026, 12, 29));
    await startApp(tester, library);
    expect(inRow('Salt Border', 'heute'), findsOneWidget);

    library.today = Day(2026, 12, 30);
    await tester.pump(const Duration(minutes: 1));

    expect(inRow('Salt Border', 'gestern'), findsOneWidget);

    // If the clock has been set back, there is only the date to show.
    library.today = Day(2026, 12, 1);
    await tester.pump(const Duration(minutes: 1));
    expect(inRow('Salt Border', '29.12.2026'), findsOneWidget);
  });

  testWidgets('entries without any value fit into every tab and order', (
    tester,
  ) async {
    for (final size in [wideWindow, narrowWindow]) {
      await tester.pumpWidget(const SizedBox());
      final library = FakeLibrary();
      for (final status in MediaStatus.values) {
        library
          ..add('B', type: MediaType.series, status: status)
          ..add('A', type: MediaType.series, status: status);
      }
      await startApp(tester, library, size: size);
      await press(tester, LogicalKeyboardKey.arrowLeft);

      for (var i = 0; i < 7; i++) {
        expect(titles(tester).first, 'A');
        await press(tester, LogicalKeyboardKey.arrowRight);
      }
    }
  });
}
