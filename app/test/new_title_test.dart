import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;
import 'package:flutter_test/flutter_test.dart' as flutter;
import 'package:movietracker/new_title/date_words.dart';
import 'package:movietracker/new_title/new_title_window.dart';
import 'package:movietracker/new_title/problem_text.dart';
import 'package:movietracker/widgets/entry_field.dart';
import 'package:movietracker_core/movietracker_core.dart';

import 'package:movietracker/item_sheet/item_sheet.dart';

import 'fake_library.dart';
import 'packed_font.dart';
import 'window_steps.dart';

/// Fields behave differently on a desktop and on a phone, which is what Flutter
/// takes for granted in tests.
void testWidgets(String description, WidgetTesterCallback test) =>
    flutter.testWidgets(
      description,
      test,
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

void main() {
  setUpAll(loadPackedFont);

  final window = find.byType(NewTitleWindow);
  final problems = find.byType(ProblemText);

  Future<void> open(
    WidgetTester tester,
    FakeLibrary library, {
    Size size = wideWindow,
  }) async {
    await startApp(tester, library, size: size);
    await press(tester, LogicalKeyboardKey.keyN, control: true);
    expect(window, findsOneWidget);
  }

  Future<void> enter(WidgetTester tester, String label, String text) async {
    await tester.enterText(fieldNamed(label), text);
    await tester.pumpAndSettle();
  }

  /// What the Enter key does in a field.
  Future<void> submit(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  Future<void> choose(
    WidgetTester tester,
    MediaStatus from,
    String status,
  ) async {
    final name = switch (from) {
      MediaStatus.watchlist => texts.statusWatchlist,
      MediaStatus.watching => texts.statusWatching,
      MediaStatus.awaitingEpisodes => texts.statusAwaitingEpisodes,
      MediaStatus.paused => texts.statusPaused,
      MediaStatus.watched => texts.statusWatched,
      MediaStatus.dropped => texts.statusDropped,
    };
    await tap(tester, named('${texts.columnStatus}, $name'));
    await tap(tester, named(status).last);
  }

  bool hasFocus(WidgetTester tester, String label) =>
      tester.widget<TextField>(fieldNamed(label)).focusNode!.hasFocus;

  group('saving', () {
    testWidgets('needs nothing but a title and the Enter key', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);

      // Without tapping the field, so it has to have the focus.
      tester.testTextInput.enterText(' Salt Border ');
      await submit(tester);

      expect(window, findsNothing);
      final item = library.created.single;
      expect(item.type, MediaType.movie);
      expect(item.status, MediaStatus.watchlist);
      expect(
        find.text(texts.titleSaved('Salt Border', texts.statusWatchlist)),
        findsOneWidget,
      );
      // The keys work again.
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(find.text(' Salt Border '), findsOneWidget);
    });

    testWidgets('takes over everything that fits the status', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);

      await enter(tester, texts.title, 'Night Ferry');
      await enter(tester, texts.columnYear, '2019');
      await enter(tester, texts.fieldReleased, '3/27');
      await tap(tester, named(texts.series));
      await choose(tester, MediaStatus.watchlist, texts.statusWatching);
      await enter(tester, texts.fieldSeason, '2');
      await enter(tester, texts.fieldEpisode, '4');
      await enter(tester, texts.fieldPosition, '47:10');
      await enter(tester, texts.fieldLink, 'https://example.org/1');
      await enter(tester, texts.fieldNote, 'from Ada');
      await enter(tester, texts.fieldDetails, 'two\nlines');
      await tap(tester, named(texts.favorite));
      await tap(tester, named(texts.save));

      final item = library.created.single;
      expect(item.title, 'Night Ferry');
      expect(item.year, 2019);
      expect(item.type, MediaType.series);
      expect(item.status, MediaStatus.watching);
      expect((item.season, item.episode), (2, 4));
      expect(item.positionSeconds, 2830);
      expect(item.link, 'https://example.org/1');
      expect(item.note, 'from Ada');
      expect(item.details, 'two\nlines');
      expect(item.favorite, isTrue);
      // Was there before the status has changed.
      expect(item.releaseDate, isNull);
      expect(item.completedOn, isNull);
    });

    testWidgets('selects the title if the tab shows it', (tester) async {
      final library = FakeLibrary([for (var i = 0; i < 100; i++) 'Title $i']);
      await open(tester, library);
      await choose(tester, MediaStatus.watchlist, texts.statusWatching);
      await enter(tester, texts.title, 'Salt Border');
      await submit(tester);

      expect(isSelected(tester, named(RegExp('^Salt Border'))), isTrue);
    });

    testWidgets('leaves the selection alone if another tab shows it', (
      tester,
    ) async {
      await startApp(tester, FakeLibrary(['Night Ferry', 'Fog Island']));
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.keyN, control: true);
      await enter(tester, texts.title, 'Salt Border');
      await submit(tester);

      expect(find.text('Salt Border'), findsNothing);
      expect(isSelected(tester, named(RegExp('^Night Ferry'))), isTrue);
    });

    testWidgets('goes on with the next title', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);
      await tap(tester, named(texts.series));
      await choose(tester, MediaStatus.watchlist, texts.statusWatching);
      await enter(tester, texts.title, 'Salt Border');
      await enter(tester, texts.fieldSeason, '3');
      await enter(tester, texts.columnTags, 'sea');
      await submit(tester);
      await tap(tester, named(texts.favorite));
      await press(tester, LogicalKeyboardKey.enter, control: true);

      expect(window, findsOneWidget);
      expect(
        find.text(texts.titleSaved('Salt Border', texts.statusWatching)),
        findsOneWidget,
      );
      // The keys mean the text while the window is open.
      expect(find.text(texts.undoKeys), findsNothing);
      expect(textIn(tester, texts.title), isEmpty);
      expect(textIn(tester, texts.fieldSeason), '1');
      expect(hasFocus(tester, texts.title), isTrue);

      tester.testTextInput.enterText('Night Ferry');
      await submit(tester);
      final MediaItem(:type, :status, :favorite) = library.items.first;
      expect((type, status), (MediaType.series, MediaStatus.watching));
      expect(favorite, isFalse);
      expect(library.created.last.tags, isEmpty);
    });

    testWidgets('does not save twice', (tester) async {
      final library = _SlowLibrary();
      await open(tester, library);
      await enter(tester, texts.title, 'Salt Border');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      // Too late to cancel it.
      await press(tester, LogicalKeyboardKey.escape);
      expect(window, findsOneWidget);

      library.isReady.complete();
      await tester.pumpAndSettle();
      expect(library.created, hasLength(1));
      expect(window, findsNothing);
    });

    testWidgets('keeps everything if it fails, until it works', (tester) async {
      final library = FakeLibrary()
        ..saveError = const StorageException(StorageProblem.diskFull);
      await open(tester, library);
      await enter(tester, texts.title, 'Salt Border');
      await submit(tester);

      final reason = find.text(texts.titleNotSaved(texts.diskFull));
      expect(reason, findsOneWidget);
      // The user has to know about it.
      await tester.pump(const Duration(minutes: 1));
      expect(reason, findsOneWidget);
      expect(textIn(tester, texts.title), 'Salt Border');

      library.saveError = null;
      await tap(tester, named(texts.retry));
      expect(window, findsNothing);
      expect(reason, findsNothing);
      expect(library.items.single.title, 'Salt Border');
    });

    testWidgets('never shows what an unexpected error says', (tester) async {
      await open(tester, FakeLibrary()..saveError = StateError('Salt Border'));
      await enter(tester, texts.title, 'Night Ferry');
      await submit(tester);

      expect(
        find.text(texts.titleNotSaved(texts.unexpectedError)),
        findsOneWidget,
      );
      expect(find.textContaining('Salt Border'), findsNothing);
      await tap(tester, named(texts.closeNotice));
      expect(
        find.text(texts.titleNotSaved(texts.unexpectedError)),
        findsNothing,
      );
    });
  });

  group('the fields', () {
    testWidgets('follow the status', (tester) async {
      await open(tester, FakeLibrary());
      await tap(tester, named(texts.series));
      final all = {
        texts.fieldSeason,
        texts.fieldEpisode,
        texts.fieldPosition,
        texts.columnRating,
        texts.fieldReleased,
        texts.fieldContinues,
        texts.columnWatchedOn,
      };

      var current = MediaStatus.watchlist;
      for (final (status, name, fields) in [
        (MediaStatus.watchlist, texts.statusWatchlist, {texts.fieldReleased}),
        (
          MediaStatus.watching,
          texts.statusWatching,
          {texts.fieldSeason, texts.fieldEpisode, texts.fieldPosition},
        ),
        (
          MediaStatus.awaitingEpisodes,
          texts.statusAwaitingEpisodes,
          {
            texts.fieldSeason,
            texts.fieldEpisode,
            texts.columnRating,
            texts.fieldContinues,
          },
        ),
        (
          MediaStatus.paused,
          texts.statusPaused,
          {texts.fieldSeason, texts.fieldEpisode, texts.fieldPosition},
        ),
        (
          MediaStatus.watched,
          texts.statusWatched,
          {texts.columnWatchedOn, texts.columnRating},
        ),
        (
          MediaStatus.dropped,
          texts.statusDropped,
          {
            texts.fieldSeason,
            texts.fieldEpisode,
            texts.fieldPosition,
            texts.columnRating,
          },
        ),
      ]) {
        if (status != current) await choose(tester, current, name);
        current = status;
        for (final field in all) {
          expect(
            fieldNamed(field),
            fields.contains(field) ? findsOneWidget : findsNothing,
            reason: '$status, $field',
          );
        }
      }

      // Movies have no episodes.
      await tap(tester, named(texts.movie));
      expect(fieldNamed(texts.fieldSeason), findsNothing);
      expect(fieldNamed(texts.fieldPosition), findsOneWidget);
    });

    testWidgets('begin with the type that the list shows', (tester) async {
      await startApp(tester, FakeLibrary());
      await press(tester, LogicalKeyboardKey.digit3, control: true);
      await press(tester, LogicalKeyboardKey.keyN, control: true);

      expect(
        isSelected(
          tester,
          find.descendant(of: window, matching: named(texts.series)),
        ),
        isTrue,
      );
    });

    testWidgets('go on when the window changes its size', (tester) async {
      await open(tester, FakeLibrary());
      for (final label in [
        texts.title,
        texts.fieldReleased,
        texts.columnTags,
      ]) {
        await tap(tester, fieldNamed(label));
        for (final size in [narrowWindow, const Size(400, 560), wideWindow]) {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          expect(hasFocus(tester, label), isTrue);
          // Without tapping the field again.
          expect(tester.testTextInput.hasAnyClients, isTrue);
          tester.testTextInput.enterText('$size');
          await tester.pumpAndSettle();
          expect(textIn(tester, label), '$size');
        }
      }
    });

    testWidgets('movies cannot wait for episodes', (tester) async {
      await open(tester, FakeLibrary());
      await tap(tester, named(texts.series));
      await choose(tester, MediaStatus.watchlist, texts.statusAwaitingEpisodes);
      await tap(tester, named(texts.movie));

      final status = named('${texts.columnStatus}, ${texts.statusWatching}');
      expect(status, findsOneWidget);
      await tap(tester, status);
      expect(named(texts.statusAwaitingEpisodes), findsNothing);
      // Closes only the menu.
      await press(tester, LogicalKeyboardKey.escape);
      expect(window, findsOneWidget);
    });

    testWidgets('count with buttons and arrow keys', (tester) async {
      await open(tester, FakeLibrary());
      await tap(tester, named(texts.series));
      await choose(tester, MediaStatus.watchlist, texts.statusWatching);

      await tap(tester, named(texts.oneMore(texts.fieldEpisode)));
      await tap(tester, named(texts.oneMore(texts.fieldEpisode)));
      await tap(tester, named(texts.oneLess(texts.fieldEpisode)));
      expect(textIn(tester, texts.fieldEpisode), '2');

      await tap(tester, fieldNamed(texts.fieldEpisode));
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(textIn(tester, texts.fieldEpisode), '3');
      for (var i = 0; i < 5; i++) {
        await press(tester, LogicalKeyboardKey.arrowDown);
      }
      expect(textIn(tester, texts.fieldEpisode), '1');

      // Another season begins with its first episode.
      await press(tester, LogicalKeyboardKey.arrowUp);
      await tap(tester, named(texts.oneMore(texts.fieldSeason)));
      expect(textIn(tester, texts.fieldSeason), '2');
      expect(textIn(tester, texts.fieldEpisode), '1');
    });

    testWidgets('can be pressed in every size', (tester) async {
      for (final (size, smallest) in [
        (wideWindow, 24.0),
        (narrowWindow, 36.0),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await open(tester, FakeLibrary(), size: size);
        await tap(tester, named(texts.series));
        await choose(tester, MediaStatus.watchlist, texts.statusWatching);
        await enter(tester, texts.title, 'Dune 2049');
        await enter(tester, texts.columnTags, 'sea');
        await submit(tester);
        final buttons = find.descendant(
          of: window,
          matching: find.byType(GestureDetector),
        );
        for (final button in tester.widgetList(buttons)) {
          if (button is! GestureDetector || button.onTap == null) continue;
          expect(
            tester.getSize(find.byWidget(button)).shortestSide,
            greaterThanOrEqualTo(smallest),
          );
        }
      }
    });

    testWidgets('have names for screen readers', (tester) async {
      await open(tester, FakeLibrary());
      await tap(tester, named(texts.series));
      await choose(tester, MediaStatus.watchlist, texts.statusWatching);

      for (final label in [
        texts.title,
        texts.columnYear,
        texts.fieldSeason,
        texts.fieldEpisode,
        texts.fieldPosition,
        texts.fieldLink,
        texts.columnTags,
        texts.fieldNote,
        texts.fieldDetails,
      ]) {
        final field = tester.getSemantics(fieldNamed(label));
        expect(field.label, startsWith(label));
        expect(field.flagsCollection.isTextField, isTrue);
      }
    });
  });

  group('dates', () {
    testWidgets('say what has been understood', (tester) async {
      await open(tester, FakeLibrary());

      await enter(tester, texts.fieldReleased, 'nonsense');
      expect(find.text('z. B. 2/27, Februar oder 14.2.27'), findsOneWidget);
      await enter(tester, texts.fieldReleased, '14 3 27');
      expect(
        find.text(texts.dayInWords(DateTime.utc(2027, 3, 14))),
        findsOneWidget,
      );
      await enter(tester, texts.fieldReleased, 'mrz');
      expect(
        find.text(texts.monthInWords(DateTime.utc(2027, 3))),
        findsOneWidget,
      );
      await enter(tester, texts.fieldReleased, '3/26');
      expect(
        find.text(
          texts.alreadyReleased(texts.monthInWords(DateTime.utc(2026, 3))),
        ),
        findsOneWidget,
      );
    });

    testWidgets('of watching say when they are still to come', (tester) async {
      await open(tester, FakeLibrary());
      await choose(tester, MediaStatus.watchlist, texts.statusWatched);

      await enter(tester, texts.columnWatchedOn, 'nonsense');
      expect(find.text('z. B. 25.12., 25 12 26 oder gestern'), findsOneWidget);
      await enter(tester, texts.columnWatchedOn, '30.12.1026');
      expect(find.text('z. B. 25.12., 25 12 26 oder gestern'), findsOneWidget);
      await enter(tester, texts.columnWatchedOn, '31.12.26');
      expect(
        find.text(texts.dayAhead(texts.dayInWords(DateTime.utc(2026, 12, 31)))),
        findsOneWidget,
      );

      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(textIn(tester, texts.columnWatchedOn), '29.12.2026');
    });

    test('have examples that are always right', () {
      final words = dateWordsOf(texts);
      List<String> examplesIn(String text) =>
          text.replaceFirst('z. B. ', '').split(RegExp(', | oder '));
      for (var i = 0; i < 1000; i++) {
        final today = Day(2026, 12, 29).plus(i);
        final release = withReleaseExamples(texts.releaseDateExamples, today);
        for (final example in examplesIn(release)) {
          final date = parseReleaseDate(example, today: today, words: words)!;
          expect(date.isReleasedOn(today), isFalse, reason: '$today: $example');
          expect(date.compareTo(ReleaseDate.onDay(today.plus(93))), isNegative);
        }
        for (final example in examplesIn(dayExamples(texts, today))) {
          final day = parseDay(
            ItemField.completedOn,
            example,
            today: today,
            words: words,
          )!;
          expect(today.daysSince(day), anyOf(1, 4), reason: '$today: $example');
        }
      }
    });

    testWidgets('mean the same after midnight', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);
      await choose(tester, MediaStatus.watchlist, texts.statusWatched);
      await enter(tester, texts.title, 'Salt Border');
      library.today = Day(2026, 12, 30);
      await press(tester, LogicalKeyboardKey.enter, control: true);
      expect(library.created.last.completedOn, Day(2026, 12, 29));

      // The next title begins with the new day.
      await enter(tester, texts.title, 'Night Ferry');
      await submit(tester);
      expect(library.created.last.completedOn, Day(2026, 12, 30));
    });

    testWidgets('of the release go on with the arrow keys', (tester) async {
      await open(tester, FakeLibrary());
      await tap(tester, fieldNamed(texts.fieldReleased));

      await press(tester, LogicalKeyboardKey.arrowUp);
      final first = textIn(tester, texts.fieldReleased);
      expect(
        find.text(texts.monthInWords(DateTime.utc(2027))),
        findsOneWidget,
        reason: first,
      );
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(
        find.text(texts.monthInWords(DateTime.utc(2027, 2))),
        findsOneWidget,
      );
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(textIn(tester, texts.fieldReleased), first);
    });

    testWidgets('of watching begin with today', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);
      await choose(tester, MediaStatus.watchlist, texts.statusWatched);
      expect(textIn(tester, texts.columnWatchedOn), texts.today);
      expect(
        find.text(texts.dayInWords(DateTime.utc(2026, 12, 29))),
        findsOneWidget,
      );

      await tap(tester, fieldNamed(texts.columnWatchedOn));
      // Not tomorrow.
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(textIn(tester, texts.columnWatchedOn), texts.today);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(
        find.text(texts.dayInWords(DateTime.utc(2026, 12, 27))),
        findsOneWidget,
      );

      await enter(tester, texts.columnWatchedOn, '2812');
      expect(
        find.text(texts.dayInWords(DateTime.utc(2026, 12, 28))),
        findsOneWidget,
      );
      await enter(tester, texts.title, 'Salt Border');
      await submit(tester);
      expect(library.created.single.completedOn, Day(2026, 12, 28));
    });

    testWidgets('of watching may be unknown', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);
      await choose(tester, MediaStatus.watchlist, texts.statusWatched);
      await enter(tester, texts.columnWatchedOn, '');
      expect(find.text(texts.dayUnknown), findsOneWidget);

      await enter(tester, texts.title, 'Salt Border');
      await submit(tester);
      expect(library.created.single.completedOn, isNull);
    });
  });

  group('the title', () {
    testWidgets('brings its year along', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);
      await enter(tester, texts.title, 'Salt Border (2021)');

      expect(find.text(texts.yearFromTitle('2021')), findsOneWidget);
      await submit(tester);
      expect(library.created.single.title, 'Salt Border (2021)');
      expect(library.created.single.year, isNull);
    });

    testWidgets('keeps a number that may belong to it', (tester) async {
      await open(tester, FakeLibrary());
      await enter(tester, texts.title, 'Salt Border 2021');
      expect(find.text(texts.yearInTitle('2021')), findsOneWidget);

      await tap(tester, named(texts.yearNotInTitle));
      expect(textIn(tester, texts.title), 'Salt Border');
      expect(textIn(tester, texts.columnYear), '2021');
      expect(hasFocus(tester, texts.title), isTrue);
      expect(find.text(texts.yearInTitle('2021')), findsNothing);
    });

    testWidgets('says that it is already there, but saves it', (tester) async {
      final library = FakeLibrary()
        ..add('Salt Border', year: 2021, status: MediaStatus.watched);
      await open(tester, library);
      final hint = find.text(
        texts.alreadyThere(
          '${texts.typeFromYear(texts.movie, '2021')}, ${texts.statusWatched}',
        ),
      );

      await enter(tester, texts.title, 'salt  border');
      expect(hint, findsOneWidget);
      // Another movie with the same name.
      await enter(tester, texts.columnYear, '1987');
      expect(hint, findsNothing);
      await enter(tester, texts.columnYear, '2021');
      expect(hint, findsOneWidget);

      await submit(tester);
      expect(library.created, hasLength(1));
    });

    for (final (name, size) in [
      ('a wide', wideWindow),
      ('a narrow', narrowWindow),
    ]) {
      testWidgets('opens what is already there in $name window', (
        tester,
      ) async {
        final library = FakeLibrary(['Night Ferry', 'Fog Island'])
          ..add('Salt Border', status: MediaStatus.watched);
        await startApp(tester, library, size: size);
        await press(tester, LogicalKeyboardKey.arrowDown);
        await press(tester, LogicalKeyboardKey.keyN, control: true);
        await enter(tester, texts.title, 'Salt Border');
        await tap(tester, named(texts.openEntry));

        expect(window, findsNothing);
        final sheet = find.byType(ItemSheet);
        expect(
          tester.widget<ItemSheet>(sheet).entry?.item.title,
          'Salt Border',
        );
        expect(tester.widget<ItemSheet>(sheet).focus.hasFocus, isTrue);
        // What was typed is not lost.
        expect(named(texts.bringBack), findsOneWidget);

        // The tab does not show this entry, so the selection goes back.
        await press(tester, LogicalKeyboardKey.escape);
        expect(sheet, findsNothing);
        await press(tester, LogicalKeyboardKey.enter);
        expect(
          tester.widget<ItemSheet>(sheet).entry?.item.title,
          'Night Ferry',
        );
      });
    }

    testWidgets('is short in the hint at the bottom', (tester) async {
      await open(tester, FakeLibrary());
      await enter(tester, texts.title, 'x' * 300);
      await submit(tester);

      expect(
        find.text(texts.titleSaved('${'x' * 60}…', texts.statusWatchlist)),
        findsOneWidget,
      );
    });
  });

  group('tags', () {
    FakeLibrary library() => FakeLibrary()
      ..add('Salt Border', tags: ['sea', 'Élan', 'season'])
      ..add('Night Ferry', tags: ['quiet']);

    testWidgets('are suggested while typing', (tester) async {
      final data = library();
      await open(tester, data);
      await enter(tester, texts.title, 'Fog Island');

      await enter(tester, texts.columnTags, 'sea');
      expect(named('sea'), findsOneWidget);
      expect(named('season'), findsOneWidget);
      expect(named(texts.createTag('sea')), findsNothing);
      expect(isSelected(tester, named('sea')), isTrue);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await submit(tester);
      expect(textIn(tester, texts.columnTags), isEmpty);
      expect(named(texts.removeTag('season')), findsOneWidget);

      // Without the accent, and with the mouse.
      await enter(tester, texts.columnTags, 'el');
      await tap(tester, named('Élan'));
      expect(hasFocus(tester, texts.columnTags), isTrue);
      // A chosen one is not suggested again.
      await enter(tester, texts.columnTags, 'sea');
      expect(named('season'), findsNothing);
      await enter(tester, texts.columnTags, 'New one');
      await tap(tester, named(texts.createTag('New one')));
      await tap(tester, named(texts.removeTag('season')));

      // Nothing left to add, so the Enter key saves.
      await submit(tester);
      expect(data.created.single.tags, ['Élan', 'New one']);
    });

    testWidgets('leave the field as wide as it was', (tester) async {
      await open(tester, library());
      final frame = find.byType(FieldFrame).last;
      final before = tester.getSize(frame);
      await enter(tester, texts.columnTags, 'sea');
      await submit(tester);
      expect(tester.getSize(frame), before);

      // The empty part belongs to it.
      await tap(tester, fieldNamed(texts.title));
      await tester.tapAt(
        tester.getRect(frame).centerRight - const Offset(9, 0),
      );
      await tester.pumpAndSettle();
      expect(hasFocus(tester, texts.columnTags), isTrue);
    });

    testWidgets('that are not added yet are saved as well', (tester) async {
      final data = library();
      await open(tester, data);
      await enter(tester, texts.title, 'Fog Island');
      await enter(tester, texts.columnTags, 'qui');
      await press(tester, LogicalKeyboardKey.enter, control: true);

      expect(data.created.single.tags, ['qui']);
      expect(textIn(tester, texts.columnTags), isEmpty);
    });

    testWidgets('that are only typed go away with Esc', (tester) async {
      await open(tester, library());
      await enter(tester, texts.columnTags, 'qui');

      await press(tester, LogicalKeyboardKey.escape);
      expect(window, findsOneWidget);
      expect(textIn(tester, texts.columnTags), isEmpty);
      expect(named('quiet'), findsNothing);
      await press(tester, LogicalKeyboardKey.escape);
      expect(window, findsNothing);
    });

    testWidgets('can be too long', (tester) async {
      await open(tester, library());
      await enter(tester, texts.columnTags, 'x' * 51);
      await submit(tester);

      // Not hidden by a suggestion.
      expect(find.text(texts.tagTooLong).hitTestable(), findsOneWidget);
      expect(textIn(tester, texts.columnTags), 'x' * 51);
    });
  });

  group('a mistake', () {
    testWidgets('is explained as soon as the user leaves the field', (
      tester,
    ) async {
      await open(tester, FakeLibrary());
      // Nothing is wrong with a title that is still missing.
      await press(tester, LogicalKeyboardKey.tab);
      expect(problems, findsNothing);

      for (final text in ['3', '30', '30.', '30.2', '30.2.']) {
        await enter(tester, texts.fieldReleased, text);
        expect(problems, findsNothing, reason: text);
      }
      await press(tester, LogicalKeyboardKey.tab);
      expect(find.text(texts.noSuchDay), findsOneWidget);
      expect(hasFocus(tester, texts.fieldReleased), isFalse);

      // Another field does not change that, but the next key in this one does.
      await enter(tester, texts.title, 'Salt Border');
      expect(find.text(texts.noSuchDay), findsOneWidget);
      await enter(tester, texts.fieldReleased, '30.');
      expect(problems, findsNothing);
      await enter(tester, texts.fieldReleased, '30.3.');
      await press(tester, LogicalKeyboardKey.tab);
      expect(problems, findsNothing);
    });

    testWidgets('can wait while the user is in another app', (tester) async {
      await open(tester, FakeLibrary());
      await enter(tester, texts.fieldLink, 'example');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      expect(hasFocus(tester, texts.fieldLink), isFalse);
      expect(problems, findsNothing);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(hasFocus(tester, texts.fieldLink), isTrue);
      expect(problems, findsNothing);
    });

    testWidgets('of several ones leads to the first', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);
      await enter(tester, texts.fieldReleased, '2027');
      await enter(tester, texts.fieldLink, 'example.org');
      await submit(tester);

      expect(window, findsOneWidget);
      expect(find.text(texts.titleMissing), findsOneWidget);
      expect(find.text(texts.monthMissingOrYear('2027')), findsOneWidget);
      expect(find.text(texts.linkInvalid), findsOneWidget);
      expect(hasFocus(tester, texts.title), isTrue);

      tester.testTextInput.enterText('Salt Border');
      await tester.pumpAndSettle();
      expect(find.text(texts.titleMissing), findsNothing);
      expect(find.text(texts.linkInvalid), findsOneWidget);
      await submit(tester);
      expect(hasFocus(tester, texts.fieldReleased), isTrue);

      // The whole text is selected, so typing replaces it.
      final field = tester.widget<TextField>(fieldNamed(texts.fieldReleased));
      expect(field.controller!.selection.textInside('2027'), '2027');
      tester.testTextInput.enterText('3/27');
      await submit(tester);
      expect(find.text(texts.linkInvalid), findsOneWidget);
      expect(library.created, isEmpty);

      tester.testTextInput.enterText('https://example.org');
      await submit(tester);
      expect(library.created, hasLength(1));
    });

    for (final (status, field, text, problem) in [
      (null, texts.title, 'x' * 301, texts.titleTooLong),
      (null, texts.columnYear, '1799', texts.yearInvalid('1880', '2036')),
      (
        null,
        texts.fieldReleased,
        'soon',
        'Bitte mindestens den Monat eingeben, zum Beispiel 2/27, Februar oder '
            '14.2.27.',
      ),
      (null, texts.fieldReleased, '3/2099', texts.yearInvalid('1880', '2036')),
      (null, texts.fieldNote, 'x' * 501, texts.noteTooLong),
      (null, texts.fieldDetails, 'x' * 20001, texts.detailsTooLong),
      (
        null,
        texts.fieldLink,
        'https://example.org/${'x' * 4096}',
        texts.linkTooLong,
      ),
      (
        texts.statusAwaitingEpisodes,
        texts.fieldContinues,
        '2027',
        texts.monthMissing('2027'),
      ),
      (texts.statusWatching, texts.fieldSeason, '0', texts.numberInvalid),
      (texts.statusWatching, texts.fieldPosition, '90', texts.positionInvalid),
      (texts.statusWatched, texts.columnRating, '11', texts.ratingInvalid),
      (texts.statusWatched, texts.columnWatchedOn, '32.1.', texts.noSuchDay),
      (
        texts.statusWatched,
        texts.columnWatchedOn,
        '12/26',
        'Bitte Tag und Monat eingeben, zum Beispiel 25.12. Liegt der Tag '
            'länger als ein Jahr zurück, auch das Jahr. Ist er unbekannt, das '
            'Feld leer lassen.',
      ),
      (
        texts.statusWatched,
        texts.columnWatchedOn,
        '30.12.26',
        texts.dayInFuture,
      ),
      (
        texts.statusWatched,
        texts.columnWatchedOn,
        '1.1.1850',
        texts.yearInvalid('1880', '2026'),
      ),
    ]) {
      testWidgets('is explained: $problem', (tester) async {
        final library = FakeLibrary();
        await open(tester, library);
        await tap(tester, named(texts.series));
        if (status != null) {
          await choose(tester, MediaStatus.watchlist, status);
        }
        await enter(tester, texts.title, 'Salt Border');
        await enter(tester, field, text);
        await press(tester, LogicalKeyboardKey.enter, control: true);

        expect(find.text(problem), findsOneWidget);
        expect(hasFocus(tester, field), isTrue);
        expect(library.created, isEmpty);
      });
    }
  });

  group('closing', () {
    Future<void> clickBeside(WidgetTester tester) async {
      await tester.tapAt(const Offset(5, 400));
      await tester.pumpAndSettle();
    }

    testWidgets('an empty window leaves nothing behind', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);
      await tap(tester, named(texts.series));
      await press(tester, LogicalKeyboardKey.escape);

      expect(window, findsNothing);
      expect(find.text(texts.titleDiscarded), findsNothing);
      expect(library.items, isEmpty);
      await press(tester, LogicalKeyboardKey.digit2, control: true);
      expect(isSelected(tester, named(texts.movies)), isTrue);
    });

    for (final (name, close) in <(String, Future<void> Function(WidgetTester))>[
      ('with Esc', (tester) => press(tester, LogicalKeyboardKey.escape)),
      ('with the button', (tester) => tap(tester, named(texts.cancel))),
      ('with a click next to it', clickBeside),
    ]) {
      testWidgets('$name can be taken back', (tester) async {
        final library = FakeLibrary();
        await open(tester, library);
        await tap(tester, named(texts.series));
        await choose(tester, MediaStatus.watchlist, texts.statusWatching);
        await enter(tester, texts.title, 'Salt Border');
        await enter(tester, texts.fieldSeason, '4');
        await enter(tester, texts.columnTags, 'sea');
        await submit(tester);
        await close(tester);
        expect(window, findsNothing);
        expect(find.text(texts.titleDiscarded), findsOneWidget);

        await tap(tester, named(texts.bringBack));
        expect(window, findsOneWidget);
        expect(find.text(texts.titleDiscarded), findsNothing);
        expect(textIn(tester, texts.title), 'Salt Border');
        expect(textIn(tester, texts.fieldSeason), '4');
        expect(named(texts.removeTag('sea')), findsOneWidget);
        expect(library.items, isEmpty);
        await submit(tester);
        expect(library.items.single.type, MediaType.series);
      });
    }

    testWidgets('does not complain anymore', (tester) async {
      await open(tester, FakeLibrary());
      for (final close in <Future<void> Function()>[
        () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
        () => tester.tap(named(texts.cancel)),
        () => tester.tapAt(const Offset(5, 400)),
      ]) {
        await enter(tester, texts.fieldLink, 'example.org');
        await close();
        for (var i = 0; i < 5; i++) {
          expect(problems, findsNothing);
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.pumpAndSettle();
        expect(window, findsNothing);
        await tap(tester, named(texts.bringBack));
      }
    });

    testWidgets('cannot be done twice while it fades out', (tester) async {
      await open(tester, FakeLibrary());
      await enter(tester, texts.title, 'Salt Border');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text(texts.titleDiscarded), findsOneWidget);
    });
  });

  group('a draft', () {
    testWidgets('is there again after the app was closed', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);
      await tap(tester, named(texts.series));
      await enter(tester, texts.title, 'Salt Border');
      await enter(tester, texts.columnTags, 'not added');
      await tester.binding.handleRequestAppExit();

      await tester.pumpWidget(const SizedBox());
      await startApp(tester, library);
      expect(window, findsOneWidget);
      expect(textIn(tester, texts.title), 'Salt Border');
      expect(textIn(tester, texts.columnTags), 'not added');
      expect(hasFocus(tester, texts.title), isTrue);
      // The next key must not replace the title.
      expect(
        tester.widget<TextField>(fieldNamed(texts.title)).controller!.selection,
        const TextSelection.collapsed(offset: 11),
      );

      await submit(tester);
      expect(library.created.single.type, MediaType.series);
      expect(library.created.single.tags, ['not added']);
      expect(library.settings[Setting.newTitle], isNull);
    });

    for (final (status, label, typed, day, later) in [
      // Not touched: the day on which the window was opened.
      (texts.statusWatched, null, 'heute', Day(2026, 12, 29), '29.12.2026'),
      (
        texts.statusWatched,
        texts.columnWatchedOn,
        'gestern',
        Day(2026, 12, 28),
        '28.12.2026',
      ),
      // Would be the one of the next year by now.
      (
        texts.statusWatched,
        texts.columnWatchedOn,
        '30.12.',
        Day(2025, 12, 30),
        '30.12.2025',
      ),
      (
        texts.statusWatched,
        texts.columnWatchedOn,
        '28.12.',
        Day(2026, 12, 28),
        '28.12.',
      ),
    ]) {
      testWidgets('keeps the day of "$typed"', (tester) async {
        final library = FakeLibrary();
        await open(tester, library);
        await choose(tester, MediaStatus.watchlist, status);
        if (label != null) await enter(tester, label, typed);
        await enter(tester, texts.title, 'Salt Border');
        Future<void> restart() async {
          await tester.binding.handleRequestAppExit();
          await tester.pumpWidget(const SizedBox());
          await startApp(tester, library);
        }

        await restart();
        expect(textIn(tester, texts.columnWatchedOn), typed);
        library.today = Day(2026, 12, 31);
        await restart();
        expect(textIn(tester, texts.columnWatchedOn), later);
        library.today = Day(2027, 1, 2);
        await restart();
        await submit(tester);
        expect(library.created.single.completedOn, day);
      });
    }

    testWidgets('keeps the day of a release', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);
      await enter(tester, texts.title, 'Salt Border');
      await enter(tester, texts.fieldReleased, '1.1.');
      await tester.binding.handleRequestAppExit();
      await tester.pumpWidget(const SizedBox());
      library.today = Day(2027, 1, 2);
      await startApp(tester, library);

      expect(textIn(tester, texts.fieldReleased), '01.01.2027');
    });

    testWidgets('is safe as soon as the user leaves the window', (
      tester,
    ) async {
      final library = FakeLibrary();
      await open(tester, library);
      await enter(tester, texts.title, 'Salt Border');
      // The computer may be shut down now, which closes nothing properly.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      final draft = library.settings[Setting.newTitle];
      expect(draft, contains('Salt Border'));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(hasFocus(tester, texts.title), isTrue);
      await submit(tester);
      expect(library.settings[Setting.newTitle], isNull);
    });

    testWidgets('is gone as soon as it is given up', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);
      await enter(tester, texts.title, 'Salt Border');
      await tester.binding.handleRequestAppExit();
      await tester.pumpWidget(const SizedBox());
      await startApp(tester, library);

      await press(tester, LogicalKeyboardKey.escape);
      expect(library.settings[Setting.newTitle], isNull);
      await tester.binding.handleRequestAppExit();
      expect(library.settings[Setting.newTitle], isNull);
    });

    testWidgets('is not worth keeping if nothing was entered', (tester) async {
      final library = FakeLibrary();
      await open(tester, library);
      await tap(tester, named(texts.series));
      await tester.binding.handleRequestAppExit();

      expect(library.settings[Setting.newTitle], isNull);
    });

    testWidgets('never keeps the app from starting or closing', (tester) async {
      final library = FakeLibrary()
        ..settings[Setting.newTitle] = '{"type":"opera"}';
      await startApp(tester, library);
      expect(window, findsNothing);
      expect(find.text(texts.noItems), findsOneWidget);

      await press(tester, LogicalKeyboardKey.keyN, control: true);
      await enter(tester, texts.title, 'Salt Border');
      library.saveError = const StorageException(StorageProblem.diskFull);
      await tester.binding.handleRequestAppExit();
      expect(library.isClosed, isTrue);
    });
  });

  group('the hint at the bottom', () {
    final hint = find.text(
      texts.titleSaved('Salt Border', texts.statusWatchlist),
    );

    Future<FakeLibrary> save(WidgetTester tester) async {
      final library = FakeLibrary();
      await open(tester, library);
      await enter(tester, texts.title, 'Salt Border');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      // Not until nothing moves anymore, because then it would be gone.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(hint, findsOneWidget);
      return library;
    }

    testWidgets('goes away after six seconds', (tester) async {
      await save(tester);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(hint, findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(hint, findsNothing);
    });

    testWidgets('stays as long as the pointer is on it', (tester) async {
      await save(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(hint));
      addTearDown(mouse.removePointer);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(hint, findsOneWidget);

      await mouse.moveTo(Offset.zero);
      await tester.pump(const Duration(seconds: 5));
      expect(hint, findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(hint, findsNothing);
    });

    testWidgets('stays as long as it has the focus', (tester) async {
      final library = await save(tester);
      final undo = named(texts.undo);
      for (var i = 0; i < 40; i++) {
        if (tester
                .getSemantics(undo)
                .flagsCollection
                .isFocused
                .toBoolOrNull() ??
            false) {
          break;
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      await tester.pump(const Duration(minutes: 1));
      expect(hint, findsOneWidget);

      await press(tester, LogicalKeyboardKey.enter);
      expect(library.items, isEmpty);
      // The keys still work, although the button is gone.
      await press(tester, LogicalKeyboardKey.digit2, control: true);
      expect(isSelected(tester, named(texts.movies)), isTrue);
    });

    testWidgets('takes back with a click', (tester) async {
      final library = await save(tester);
      expect(find.text(texts.undoKeys), findsOneWidget);

      await tap(tester, named(texts.undo));
      expect(library.items, isEmpty);
      expect(hint, findsNothing);
      expect(find.text(texts.undone), findsOneWidget);
    });

    testWidgets('the keys take back without it', (tester) async {
      final library = await save(tester);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();

      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      expect(library.items, isEmpty);
      expect(find.text(texts.undone), findsOneWidget);
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      expect(find.text(texts.nothingToUndo), findsOneWidget);
    });

    testWidgets('says why nothing could be taken back', (tester) async {
      final library = await save(tester);
      library.saveError = const StorageException(StorageProblem.unavailable);
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      expect(
        find.text(texts.notUndone(texts.dataFolderUnavailable)),
        findsOneWidget,
      );

      library.saveError = null;
      await tap(tester, named(texts.retry));
      expect(library.items, isEmpty);
    });

    testWidgets('the keys mean the text while one is being typed', (
      tester,
    ) async {
      final library = await save(tester);
      await press(tester, LogicalKeyboardKey.keyN, control: true);
      await enter(tester, texts.title, 'Night');
      await press(tester, LogicalKeyboardKey.keyZ, control: true);

      expect(library.items, hasLength(1));
      expect(window, findsOneWidget);
    });

    testWidgets('does not cover the buttons of a narrow window', (
      tester,
    ) async {
      await open(tester, FakeLibrary(), size: narrowWindow);
      await enter(tester, texts.title, 'Salt Border');
      await press(tester, LogicalKeyboardKey.enter, control: true);

      expect(
        tester.getRect(hint).bottom,
        lessThan(tester.getRect(named(texts.save)).top),
      );
      await enter(tester, texts.title, 'Night Ferry');
      await tap(tester, named(texts.save));
      expect(window, findsNothing);
    });
  });

  testWidgets('the list below the window cannot be used', (tester) async {
    await startApp(tester, FakeLibrary(['Salt Border']));
    final row = find.semantics.byLabel(RegExp('^Salt Border'));
    expect(row, findsOne);
    await press(tester, LogicalKeyboardKey.keyN, control: true);
    expect(row, findsNothing);

    for (var i = 0; i < 40; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final context = FocusManager.instance.primaryFocus!.context!;
      expect(
        context.findAncestorWidgetOfExactType<NewTitleWindow>(),
        isNotNull,
      );
    }
  });
}

/// Saves only after [isReady].
class _SlowLibrary extends FakeLibrary {
  final isReady = Completer<void>();

  @override
  Future<String> createItem(NewItem input) async {
    await isReady.future;
    return super.createItem(input);
  }
}
