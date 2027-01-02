import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;
import 'package:flutter_test/flutter_test.dart' as flutter;
import 'package:movietracker/input/tag_field.dart';
import 'package:movietracker/item_sheet/item_sheet.dart';
import 'package:movietracker/item_sheet/release_hint.dart';
import 'package:movietracker/widgets/entry_field.dart';
import 'package:movietracker_core/movietracker_core.dart';

import 'fake_clipboard.dart';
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

const _title = 'Salt Border';

void main() {
  setUpAll(loadPackedFont);

  final sheet = find.byType(ItemSheet);
  final problem = find.byType(ProblemText);
  Finder inSheet(Object what) => find.descendant(
    of: sheet,
    matching: what is Finder ? what : find.text('$what'),
  );

  /// What a screen reader finds in the entry.
  Finder value(String name) => inSheet(named(name));

  /// A series with every value, unless [change] says something else.
  FakeLibrary library([MediaItem Function(MediaItem item)? change]) {
    final library = FakeLibrary()
      ..settings.remove(Setting.splitWide)
      ..add(
        _title,
        type: MediaType.series,
        year: 2019,
        season: 2,
        episode: 5,
        positionSeconds: 1421,
        ratingTenths: 85,
        note: 'with Alex',
        details: 'first line',
        link: 'https://films.example/12',
        lastWatchedOn: Day(2026, 12, 27),
        tags: ['Coast'],
        watchedOn: [Day(2025, 1, 2)],
      );
    if (change != null) library.change(_title, change);
    return library;
  }

  MediaItem itemOf(FakeLibrary library) => library.items.last;

  /// Shows the only entry next to the list, whatever its status is.
  Future<void> open(
    WidgetTester tester,
    FakeLibrary library, {
    Size size = wideWindow,
  }) async {
    await startApp(tester, library, size: size);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    if (size != wideWindow) await press(tester, LogicalKeyboardKey.enter);
    expect(sheet, findsOneWidget);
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

  bool hasFocus(WidgetTester tester, String label) =>
      tester.widget<TextField>(fieldNamed(label)).focusNode!.hasFocus;

  Finder notice(String change, {String title = _title}) =>
      find.text(texts.itemChanged(title, change));
  Finder refusal(String reason) =>
      find.text(texts.itemNotChanged(_title, reason));

  /// A place in the entry where nothing is.
  Future<void> clickBeside(WidgetTester tester) async {
    await tester.tapAt(tester.getBottomLeft(sheet) + const Offset(4, -4));
    await tester.pumpAndSettle();
  }

  group('a value can be changed:', () {
    /// With the mouse, with nothing but the keyboard, and when it cannot be
    /// saved at first. Afterwards, the value is called [then].
    void check(
      String what, {
      required String click,
      required String field,
      String? firstField,
      required String before,
      required String text,
      required String says,
      required Object? Function(MediaItem item) read,
      required Object? after,
      required String then,
      MediaStatus status = MediaStatus.watching,
      String title = _title,
      bool hasSeveralLines = false,
    }) {
      FakeLibrary entriesWithValue() => library(
        (item) => item.copyWith(
          status: status,
          releaseDate: () =>
              status == MediaStatus.watching ? null : ReleaseDate(2027, 3),
        ),
      );
      Future<void> save(WidgetTester tester) => hasSeveralLines
          ? press(tester, LogicalKeyboardKey.enter, control: true)
          : submit(tester);

      testWidgets('$what, with the mouse', (tester) async {
        final entries = entriesWithValue();
        final old = read(itemOf(entries));
        await open(tester, entries);

        await tap(tester, value(click));
        expect(hasFocus(tester, firstField ?? field), isTrue);
        expect(textIn(tester, field), before);
        await enter(tester, field, text);
        await save(tester);

        expect(read(itemOf(entries)), after);
        expect(inSheet(find.byType(EntryField)), findsNothing);
        expect(value(then), findsOneWidget);
        expect(notice(says, title: title), findsOneWidget);

        await tap(tester, find.text(texts.undo));
        expect(read(itemOf(entries)), old);
        expect(value(click), findsOneWidget);
      });

      testWidgets('$what, with the keyboard', (tester) async {
        final entries = entriesWithValue();
        final old = read(itemOf(entries));
        await open(tester, entries);

        await tabTo(tester, click);
        await press(tester, LogicalKeyboardKey.enter);
        expect(hasFocus(tester, firstField ?? field), isTrue);
        for (var i = 0; i < 2 && !hasFocus(tester, field); i++) {
          await press(tester, LogicalKeyboardKey.tab);
        }
        expect(hasFocus(tester, field), isTrue);
        tester.testTextInput.enterText(text);
        await save(tester);

        expect(read(itemOf(entries)), after);
        // The user goes on from there.
        expect(focusedName(tester), then);

        await press(tester, LogicalKeyboardKey.keyZ, control: true);
        expect(read(itemOf(entries)), old);
        expect(focusedName(tester), click);
      });

      testWidgets('$what, when it cannot be saved at first', (tester) async {
        final entries = entriesWithValue()
          ..saveError = const StorageException(
            StorageProblem.diskFull,
            code: 13,
          );
        final old = read(itemOf(entries));
        await open(tester, entries);

        await tap(tester, value(click));
        await enter(tester, field, text);
        await save(tester);
        expect(read(itemOf(entries)), old);
        expect(value(click), findsOneWidget);
        expect(find.text(texts.changeNotSaved(texts.diskFull)), findsOneWidget);

        entries.saveError = null;
        await tap(tester, find.text(texts.retry));
        expect(read(itemOf(entries)), after);
        expect(value(then), findsOneWidget);
        expect(notice(says, title: title), findsOneWidget);
      });
    }

    check(
      'the title',
      click: _title,
      field: texts.title,
      before: _title,
      text: ' Night  Ferry ',
      says: 'Titel gespeichert',
      title: 'Night Ferry',
      read: (item) => item.title,
      after: 'Night Ferry',
      then: 'Night Ferry',
    );
    check(
      'the year',
      click: 'Jahr, 2019',
      field: texts.columnYear,
      before: '2019',
      text: '2020',
      says: 'Jahr 2020',
      read: (item) => item.year,
      after: 2020,
      then: 'Jahr, 2020',
    );
    check(
      'no year',
      click: 'Jahr, 2019',
      field: texts.columnYear,
      before: '2019',
      text: '',
      says: 'Jahr entfernt',
      read: (item) => item.year,
      after: null,
      then: texts.addYear,
    );
    check(
      'the position',
      click: 'Stand, Staffel 2, Folge 5 · 0:23:41',
      field: texts.fieldPosition,
      firstField: texts.fieldSeason,
      before: '0:23:41',
      text: '47:10',
      says: 'Staffel 2, Folge 5 · 0:47:10',
      read: (item) => item.positionSeconds,
      after: 47 * 60 + 10,
      then: 'Stand, Staffel 2, Folge 5 · 0:47:10',
    );
    check(
      'the link',
      click: 'Link, films.example',
      field: texts.fieldLink,
      before: 'https://films.example/12',
      text: 'https://other.example/13',
      says: 'Link other.example',
      read: (item) => item.link,
      after: 'https://other.example/13',
      then: 'Link, other.example',
    );
    check(
      'no link',
      click: 'Link, films.example',
      field: texts.fieldLink,
      before: 'https://films.example/12',
      text: ' ',
      says: 'Link entfernt',
      read: (item) => item.link,
      after: null,
      then: texts.withoutLink,
    );
    check(
      'the note',
      click: 'Notiz, with Alex',
      field: texts.fieldNote,
      before: 'with Alex',
      text: 'alone',
      says: 'Notiz gespeichert',
      read: (item) => item.note,
      after: 'alone',
      then: 'Notiz, alone',
    );
    check(
      'the release date, and the year stays',
      click: 'Geht weiter, März 2027',
      field: texts.columnReleaseDate,
      before: 'März 2027',
      text: '14.3.27',
      says: 'Termin 14.03.2027',
      status: MediaStatus.awaitingEpisodes,
      read: (item) => (item.releaseDate, item.year),
      after: (ReleaseDate(2027, 3, 14), 2019),
      then: 'Geht weiter, 14.03.2027',
    );
    check(
      'a release date that is over',
      click: 'Erscheint, März 2027',
      field: texts.columnReleaseDate,
      before: 'März 2027',
      text: 'gestern',
      says: 'Termin 28.12.2026, schon erschienen',
      status: MediaStatus.watchlist,
      read: (item) => (item.releaseDate, item.releaseHintHidden),
      after: (ReleaseDate(2026, 12, 28), true),
      then: 'Erschienen, 28.12.2026',
    );
    check(
      'the rating',
      click: 'Note, 8,5',
      field: texts.columnRating,
      before: '8,5',
      text: '9',
      says: 'Note 9,0',
      read: (item) => item.ratingTenths,
      after: 90,
      then: 'Note, 9,0',
    );
    check(
      'the last day',
      click: 'Zuletzt, 27.12.2026, vor 2 Tagen',
      field: texts.columnLastWatched,
      before: '27.12.2026',
      text: 'gestern',
      says: 'Zuletzt gesehen 28.12.2026',
      read: (item) => item.lastWatchedOn,
      after: Day(2026, 12, 28),
      then: 'Zuletzt, 28.12.2026, gestern',
    );
    check(
      'no last day',
      click: 'Zuletzt, 27.12.2026, vor 2 Tagen',
      field: texts.columnLastWatched,
      before: '27.12.2026',
      text: '',
      says: 'Datum entfernt',
      read: (item) => item.lastWatchedOn,
      after: null,
      then: 'Zuletzt, ${texts.addDay}',
    );
    check(
      'everything else',
      click: 'Sonstiges, first line',
      field: texts.fieldDetails,
      before: 'first line',
      text: 'first line\nsecond line',
      says: 'Sonstiges gespeichert',
      read: (item) => item.details,
      after: 'first line\nsecond line',
      then: 'Sonstiges, first line\nsecond line',
      hasSeveralLines: true,
    );
  });

  testWidgets('everything else has several lines', (tester) async {
    final entries = library();
    await open(tester, entries);
    await tap(tester, value('Sonstiges, first line'));
    await enter(tester, texts.fieldDetails, 'first line\nsecond line');
    await press(tester, LogicalKeyboardKey.enter);
    expect(fieldNamed(texts.fieldDetails), findsOneWidget);

    await press(tester, LogicalKeyboardKey.enter, control: true);
    expect(itemOf(entries).details, 'first line\nsecond line');
    expect(notice('Sonstiges gespeichert'), findsOneWidget);
  });

  group('an open field', () {
    testWidgets('opens and closes with the keyboard', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tabTo(tester, 'Note, 8,5');
      await press(tester, LogicalKeyboardKey.enter);
      expect(hasFocus(tester, texts.columnRating), isTrue);
      // All of it is selected, so the next key replaces it.
      expect(
        tester
            .widget<TextField>(fieldNamed(texts.columnRating))
            .controller!
            .selection,
        const TextSelection(baseOffset: 0, extentOffset: 3),
      );

      tester.testTextInput.enterText('7');
      await submit(tester);
      expect(itemOf(entries).ratingTenths, 70);
      expect(focusedName(tester), 'Note, 7,0');

      // The Tab key saves as well and goes on.
      await press(tester, LogicalKeyboardKey.enter);
      tester.testTextInput.enterText('6');
      await press(tester, LogicalKeyboardKey.tab);
      expect(itemOf(entries).ratingTenths, 60);
      expect(inSheet(find.byType(EntryField)), findsNothing);
      expect(focusedName(tester), 'Tags, Coast');
    });

    testWidgets('is saved by a click anywhere else', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value('Note, 8,5'));
      await enter(tester, texts.columnRating, '7');
      await clickBeside(tester);
      expect(itemOf(entries).ratingTenths, 70);
      expect(inSheet(find.byType(EntryField)), findsNothing);
      // The keys work again.
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(isSelected(tester, tabNamed(texts.statusWatching, 1)), isTrue);
    });

    testWidgets('is saved by a click on another value, which opens', (
      tester,
    ) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value('Note, 8,5'));
      await enter(tester, texts.columnRating, '7');
      await tap(tester, value('Notiz, with Alex'));
      expect(itemOf(entries).ratingTenths, 70);
      expect(inSheet(find.byType(EntryField)), findsOneWidget);
      expect(hasFocus(tester, texts.fieldNote), isTrue);
    });

    testWidgets('closes with Esc without saving', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tabTo(tester, 'Note, 8,5');
      await press(tester, LogicalKeyboardKey.enter);
      await enter(tester, texts.columnRating, '7');
      await press(tester, LogicalKeyboardKey.escape);
      expect(itemOf(entries).ratingTenths, 85);
      expect(focusedName(tester), 'Note, 8,5');
      expect(tester.widget<ItemSheet>(sheet).focus.hasFocus, isTrue);

      // The next one goes back to the list.
      await press(tester, LogicalKeyboardKey.escape);
      expect(tester.widget<ItemSheet>(sheet).focus.hasFocus, isFalse);
    });

    testWidgets('says nothing if nothing has changed', (tester) async {
      final entries = library(
        (item) => item.copyWith(
          status: MediaStatus.awaitingEpisodes,
          positionSeconds: () => null,
          releaseDate: () => ReleaseDate(2027, 3),
        ),
      );
      final before = itemOf(entries);
      await open(tester, entries);
      for (final name in [
        _title,
        'Jahr, 2019',
        'Stand, Wartet auf Staffel 2, Folge 5',
        'Link, films.example',
        'Notiz, with Alex',
        'Geht weiter, März 2027',
        'Note, 8,5',
        'Tags, Coast',
        'Zuletzt, 27.12.2026, vor 2 Tagen',
        'Durchgang, 02.01.2025',
        'Sonstiges, first line',
      ]) {
        await tap(tester, value(name));
        expect(inSheet(find.byType(EntryField)), findsWidgets, reason: name);
        await clickBeside(tester);
        expect(inSheet(find.byType(EntryField)), findsNothing, reason: name);
        expect(find.text(texts.undo), findsNothing, reason: name);
      }
      expect(itemOf(entries), before);
    });

    testWidgets('stays open with the reason if something is wrong', (
      tester,
    ) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value('Note, 8,5'));
      await enter(tester, texts.columnRating, '11');
      // Nothing is wrong while the user is typing.
      expect(problem, findsNothing);
      await submit(tester);
      expect(inSheet(texts.ratingInvalid), findsOneWidget);
      expect(hasFocus(tester, texts.columnRating), isTrue);
      expect(textIn(tester, texts.columnRating), '11');

      await enter(tester, texts.columnRating, '1');
      expect(problem, findsNothing);
      await submit(tester);
      expect(itemOf(entries).ratingTenths, 10);
    });

    testWidgets('goes back to the old value if something wrong is left', (
      tester,
    ) async {
      final entries = library();
      await open(tester, entries);
      for (final (click, field, text, reason) in [
        ('Note, 8,5', texts.columnRating, 'good', texts.ratingInvalid),
        (_title, texts.title, ' ', texts.titleMissing),
        (
          'Link, films.example',
          texts.fieldLink,
          'films.example',
          texts.linkInvalid,
        ),
      ]) {
        final before = itemOf(entries);
        await tap(tester, value(click));
        await enter(tester, field, text);
        await clickBeside(tester);
        expect(itemOf(entries), before);
        expect(value(click), findsOneWidget);
        expect(refusal(reason), findsOneWidget);
      }
    });

    testWidgets('has the keys for itself', (tester) async {
      final system = FakeClipboard(tester.binding);
      final entries = library()..add('Fog Island');
      await open(tester, entries);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tap(tester, value('Notiz, with Alex'));
      for (final key in [
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.home,
        LogicalKeyboardKey.end,
        LogicalKeyboardKey.pageDown,
      ]) {
        await press(tester, key);
        expect(hasFocus(tester, texts.fieldNote), isTrue, reason: '$key');
      }
      await press(tester, LogicalKeyboardKey.keyA, control: true);
      await press(tester, LogicalKeyboardKey.keyC, control: true);
      expect(system.text, 'with Alex');
      system.text = 'https://other.example/1';
      await press(tester, LogicalKeyboardKey.keyV, control: true);
      expect(textIn(tester, texts.fieldNote), 'https://other.example/1');
      expect(itemOf(entries).link, 'https://films.example/12');
    });

    testWidgets('stays as it is while the user is in another app', (
      tester,
    ) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value('Note, 8,5'));
      await enter(tester, texts.columnRating, '7');
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pumpAndSettle();
        expect(textIn(tester, texts.columnRating), '7');
        expect(itemOf(entries).ratingTenths, 85);
      }
      expect(hasFocus(tester, texts.columnRating), isTrue);
    });

    testWidgets('is saved when the app closes, if it can be', (tester) async {
      for (final (text, after) in [('7', 70), ('11', 85)]) {
        await tester.pumpWidget(const SizedBox());
        final entries = library();
        await open(tester, entries);
        await tap(tester, value('Note, 8,5'));
        await enter(tester, texts.columnRating, text);
        await tester.binding.handleRequestAppExit();
        expect(entries.isClosed, isTrue);
        expect(itemOf(entries).ratingTenths, after);
      }
    });

    testWidgets('is saved when its entry disappears', (tester) async {
      for (final (size, leave) in [
        // Another tab closes the entry.
        (
          mediumWindow,
          () => press(tester, LogicalKeyboardKey.digit2, control: true),
        ),
        (
          wideWindow,
          () async {
            // Not wide enough for both anymore.
            tester.view.physicalSize = mediumWindow;
            await tester.pumpAndSettle();
          },
        ),
        (
          wideWindow,
          () => press(tester, LogicalKeyboardKey.keyN, control: true),
        ),
      ]) {
        await tester.pumpWidget(const SizedBox());
        final entries = library();
        await open(tester, entries, size: size);
        await tap(tester, value('Note, 8,5'));
        await enter(tester, texts.columnRating, '7');
        await leave();
        expect(itemOf(entries).ratingTenths, 70);
      }
    });

    testWidgets('goes along when the entry gets another place', (tester) async {
      final entries = library();
      await open(tester, entries, size: mediumWindow);
      await tap(tester, value('Note, 8,5'));
      await enter(tester, texts.columnRating, '7');
      tester.view.physicalSize = narrowWindow;
      await tester.pumpAndSettle();
      expect(textIn(tester, texts.columnRating), '7');
      expect(hasFocus(tester, texts.columnRating), isTrue);
    });

    testWidgets('stays open while the hint at the bottom is used', (
      tester,
    ) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value(texts.favorite));
      await tap(tester, value('Notiz, with Alex'));
      await enter(tester, texts.fieldNote, 'alone');
      await tap(tester, find.text(texts.undo));
      expect(itemOf(entries).favorite, isFalse);
      expect(textIn(tester, texts.fieldNote), 'alone');
      expect(hasFocus(tester, texts.fieldNote), isTrue);
      await submit(tester);
      expect(itemOf(entries).note, 'alone');
    });
  });

  group('a field closes when its value is gone', () {
    Future<void> undo(WidgetTester tester) async {
      await tap(tester, find.text(texts.undo));
      expect(inSheet(find.byType(EntryField)), findsNothing);
      // The keys work again.
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(isSelected(tester, tabNamed(texts.statusWatching, 1)), isTrue);
    }

    testWidgets('with a viewing', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value(texts.addViewing));
      await enter(tester, texts.columnWatchedOn, '24.12.');
      await undo(tester);
      expect(value('Durchgang, 02.01.2025'), findsOneWidget);
      expect(value('Durchgang, 29.12.2026'), findsNothing);
    });

    testWidgets('with the status', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value('Status, Schaue ich'));
      await tap(tester, named(texts.statusAwaitingEpisodes).last);
      await tap(tester, value('Geht weiter, ${texts.addReleaseDate}'));
      await enter(tester, texts.columnReleaseDate, '2027');
      await undo(tester);
      expect(itemOf(entries).releaseDate, isNull);
    });

    testWidgets('with its entry', (tester) async {
      final entries = library()..settings[Setting.splitWide] = 'true';
      await startApp(tester, entries);
      await press(tester, LogicalKeyboardKey.keyN, control: true);
      await enter(tester, texts.title, 'Night Ferry');
      await tap(tester, named(texts.save));
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await tap(tester, find.text('Night Ferry').first);
      await tap(tester, value('Notiz, ${texts.addValue}'));
      await enter(tester, texts.fieldNote, 'alone');
      await undo(tester);
      expect(entries.items.where((it) => it.title == 'Night Ferry'), isEmpty);
      expect(problem, findsNothing);
    });
  });

  testWidgets('a long title has several lines, but no line breaks', (
    tester,
  ) async {
    final entries = library();
    await open(tester, entries);
    await tap(tester, value(_title));
    final height = tester.getSize(fieldNamed(texts.title)).height;
    final title = ('Salt Border ' * 25).trim();
    await enter(tester, texts.title, title.replaceFirst(' ', '\n'));
    expect(
      tester.getSize(fieldNamed(texts.title)).height,
      greaterThan(3 * height),
    );
    await press(tester, LogicalKeyboardKey.enter);
    await submit(tester);
    expect(itemOf(entries).title, title);
  });

  testWidgets('everything else can be very long', (tester) async {
    final entries = library();
    await open(tester, entries);
    await tap(tester, value('Sonstiges, first line'));
    final text = ('some words\n' * 2000).substring(0, 19999);
    await enter(tester, texts.fieldDetails, text);
    await press(tester, LogicalKeyboardKey.enter, control: true);
    expect(itemOf(entries).details, text.trim());
  });

  group('the current episode', () {
    const click = 'Stand, Staffel 2, Folge 5 · 0:23:41';

    testWidgets('is saved as one change', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value(click));
      expect(hasFocus(tester, texts.fieldSeason), isTrue);
      await enter(tester, texts.fieldSeason, '3');
      await press(tester, LogicalKeyboardKey.tab);
      expect(hasFocus(tester, texts.fieldEpisode), isTrue);
      // Nothing is saved before the user leaves all three fields.
      expect(itemOf(entries).season, 2);
      await enter(tester, texts.fieldEpisode, '4');
      await enter(tester, texts.fieldPosition, '5:00');
      await press(tester, LogicalKeyboardKey.tab);

      final item = itemOf(entries);
      expect((item.season, item.episode, item.positionSeconds), (3, 4, 300));
      expect(item.lastWatchedOn, entries.today);
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      expect(value(click), findsOneWidget);
    });

    testWidgets('has buttons and keys for the next one', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value(click));
      await tap(tester, value(texts.oneMore(texts.fieldEpisode)));
      await tap(tester, fieldNamed(texts.fieldEpisode));
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(textIn(tester, texts.fieldEpisode), '7');
      // The position belongs to the old episode.
      expect(textIn(tester, texts.fieldPosition), '');
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(textIn(tester, texts.fieldPosition), '0:23:41');

      await tap(tester, value(texts.oneMore(texts.fieldSeason)));
      expect(textIn(tester, texts.fieldEpisode), '1');
      await submit(tester);
      final item = itemOf(entries);
      expect((item.season, item.episode, item.positionSeconds), (3, 1, null));
    });

    testWidgets('can only be another one once it is known', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value(click));
      await enter(tester, texts.fieldEpisode, '');
      await submit(tester);
      expect(inSheet(texts.numberInvalid), findsOneWidget);
      expect(hasFocus(tester, texts.fieldEpisode), isTrue);
    });

    testWidgets('begins with 1 where the user has left it out', (tester) async {
      final entries = library(
        (item) => item.copyWith(
          season: () => null,
          episode: () => null,
          positionSeconds: () => null,
        ),
      );
      await open(tester, entries);
      await tap(tester, value('Stand, Noch nicht angefangen'));
      await submit(tester);
      expect(itemOf(entries).season, isNull);

      await tap(tester, value('Stand, Noch nicht angefangen'));
      await enter(tester, texts.fieldSeason, '4');
      await submit(tester);
      expect((itemOf(entries).season, itemOf(entries).episode), (4, 1));
    });

    testWidgets('only has the fields that there are', (tester) async {
      for (final (type, status, text, count) in [
        (MediaType.movie, MediaStatus.watching, '0:23:41', 1),
        (
          MediaType.series,
          MediaStatus.awaitingEpisodes,
          'Wartet auf Staffel 2, Folge 5',
          2,
        ),
        (MediaType.series, MediaStatus.watched, 'Staffel 2, Folge 5', 2),
      ]) {
        await tester.pumpWidget(const SizedBox());
        final isMovie = type == MediaType.movie;
        await open(
          tester,
          library(
            (item) => item.copyWith(
              type: type,
              status: status,
              season: isMovie ? () => null : null,
              episode: isMovie ? () => null : null,
              positionSeconds: isMovie ? null : () => null,
            ),
          ),
        );
        await tap(tester, value('Stand, $text'));
        expect(inSheet(find.byType(EntryField)), findsNWidgets(count));
      }

      // There is nothing to enter for a movie that is done.
      await tester.pumpWidget(const SizedBox());
      await open(
        tester,
        FakeLibrary()
          ..settings.remove(Setting.splitWide)
          ..add(_title, status: MediaStatus.watched),
      );
      expect(inSheet(texts.completelyWatched), findsOneWidget);
      expect(value('Stand, ${texts.completelyWatched}'), findsNothing);
    });
  });

  testWidgets('the status and the type have a menu', (tester) async {
    final entries = library();
    await open(tester, entries);
    await tap(tester, value('Status, Schaue ich'));
    await tap(tester, named(texts.statusAwaitingEpisodes).last);
    expect(itemOf(entries).status, MediaStatus.awaitingEpisodes);
    expect(notice(texts.statusAwaitingEpisodes), findsOneWidget);

    await tap(tester, value('Typ, Serie'));
    await tap(tester, named(texts.movie).last);
    expect(itemOf(entries).type, MediaType.movie);
    // Movies do not wait for episodes.
    expect(itemOf(entries).status, MediaStatus.watching);
    expect(notice('jetzt als Film'), findsOneWidget);

    // Together with what has changed along with it.
    await press(tester, LogicalKeyboardKey.keyZ, control: true);
    expect(itemOf(entries).status, MediaStatus.awaitingEpisodes);
    expect(itemOf(entries).season, 2);
    await press(tester, LogicalKeyboardKey.keyZ, control: true);
    expect(itemOf(entries).status, MediaStatus.watching);

    // By hand, it is a viewing from today (SPEC.md §4.4).
    await tap(tester, value('Status, Schaue ich'));
    await tap(tester, named(texts.statusWatched).last);
    expect(value('Durchgang, 29.12.2026'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.keyZ, control: true);
    expect(value('Durchgang, 29.12.2026'), findsNothing);
  });

  group('what needs only one press works as well:', () {
    /// [hasChanged] is about what [press] does to the entry.
    void check(
      String what, {
      required String name,
      required bool Function(TaggedItem entry) hasChanged,
      required String says,
      MediaStatus status = MediaStatus.watching,
      String? opens,
      LogicalKeyboardKey? keyInMenu,
    }) {
      FakeLibrary entriesWithValue() => library(
        (item) => item.copyWith(
          status: status,
          releaseDate: () =>
              status == MediaStatus.watching ? null : ReleaseDate(2026, 12, 20),
        ),
      );
      TaggedItem shown(WidgetTester tester) =>
          tester.widget<ItemSheet>(sheet).entry!;

      /// Presses it with the keyboard.
      Future<void> use(WidgetTester tester) async {
        if (opens != null) {
          await tabTo(tester, opens);
          await press(tester, LogicalKeyboardKey.enter);
          // The buttons inside come before the field.
          for (var i = 0; i < 9 && focusedName(tester) != name; i++) {
            await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
            await press(tester, LogicalKeyboardKey.tab);
            await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
          }
          expect(focusedName(tester), name);
        } else {
          await tabTo(tester, name);
        }
        await press(tester, LogicalKeyboardKey.enter);
        if (keyInMenu == null) return;
        await press(tester, keyInMenu);
        await press(tester, LogicalKeyboardKey.enter);
      }

      testWidgets('$what, with the keyboard', (tester) async {
        await open(tester, entriesWithValue());
        await use(tester);
        expect(hasChanged(shown(tester)), isTrue);
        expect(notice(says), findsOneWidget);

        // The keys still work, even if the button is gone.
        await press(tester, LogicalKeyboardKey.escape);
        await press(tester, LogicalKeyboardKey.keyZ, control: true);
        expect(hasChanged(shown(tester)), isFalse);
        await press(tester, LogicalKeyboardKey.escape);
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(
          isSelected(tester, named(RegExp('^${texts.statusWatching}, '))),
          isTrue,
        );
      });

      testWidgets('$what, when it cannot be saved at first', (tester) async {
        final entries = entriesWithValue()..saveError = StateError('broken');
        await open(tester, entries);
        await use(tester);
        expect(hasChanged(shown(tester)), isFalse);

        entries.saveError = null;
        await tap(tester, find.text(texts.retry));
        expect(hasChanged(shown(tester)), isTrue);
        expect(notice(says), findsOneWidget);
      });
    }

    check(
      'the star',
      name: texts.favorite,
      hasChanged: (entry) => entry.item.favorite,
      says: 'als Favorit markiert',
    );
    check(
      'the status',
      name: 'Status, Schaue ich',
      keyInMenu: LogicalKeyboardKey.arrowDown,
      hasChanged: (entry) => entry.item.status == MediaStatus.watchlist,
      says: texts.statusWatchlist,
    );
    check(
      'the type',
      name: 'Typ, Serie',
      keyInMenu: LogicalKeyboardKey.arrowUp,
      hasChanged: (entry) => entry.item.type == MediaType.movie,
      says: 'jetzt als Film',
    );
    check(
      'a new viewing',
      name: texts.addViewing,
      hasChanged: (entry) => entry.viewings.length == 2,
      says: 'Durchgang vom 29.12.2026',
    );
    check(
      'removing a viewing',
      name: 'Durchgang entfernen, 02.01.2025',
      hasChanged: (entry) => entry.viewings.isEmpty,
      says: 'Durchgang entfernt',
    );
    check(
      'removing a tag',
      opens: 'Tags, Coast',
      name: texts.removeTag('Coast'),
      hasChanged: (entry) => entry.tags.isEmpty,
      says: 'Tag „Coast“ entfernt',
    );
    check(
      'hiding that it is out',
      name: texts.hideRelease,
      status: MediaStatus.awaitingEpisodes,
      hasChanged: (entry) => entry.item.releaseHintHidden,
      says: 'Hinweis ausgeblendet',
    );
  });

  group('the star', () {
    testWidgets('makes it a favorite', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value(texts.favorite));
      expect(itemOf(entries).favorite, isTrue);
      expect(notice('als Favorit markiert'), findsOneWidget);
      await tap(tester, value(texts.favorite));
      expect(itemOf(entries).favorite, isFalse);
      expect(notice('kein Favorit mehr'), findsOneWidget);
    });

    testWidgets('leaves it open even if the list only has favorites', (
      tester,
    ) async {
      final entries = library((item) => item.copyWith(favorite: true));
      await open(tester, entries);
      await tap(tester, named(texts.onlyFavorites));
      await tap(tester, value(texts.favorite));
      expect(find.text(texts.noMatches), findsOneWidget);
      expect(inSheet(_title), findsOneWidget);
      await tap(tester, value(texts.favorite));
      expect(find.text(texts.noMatches), findsNothing);
    });
  });

  group('tags', () {
    List<String> tagsOf(FakeLibrary library) => [
      for (final tag in library.tagsOf[itemOf(library).id]!) tag.name,
    ];

    testWidgets('are added one after the other', (tester) async {
      final entries = library()..add('Fog Island', tags: ['Mystery']);
      await open(tester, entries);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tap(tester, value('Tags, Coast'));
      await enter(tester, texts.columnTags, 'mys');
      await submit(tester);
      expect(tagsOf(entries), ['Coast', 'Mystery']);
      expect(notice('Tag „Mystery“ hinzugefügt'), findsOneWidget);
      expect(textIn(tester, texts.columnTags), '');
      expect(hasFocus(tester, texts.columnTags), isTrue);

      // One that is not confirmed is saved as well.
      await enter(tester, texts.columnTags, 'Winter');
      await clickBeside(tester);
      expect(tagsOf(entries), ['Coast', 'Mystery', 'Winter']);
      expect(find.byType(TagField), findsNothing);
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      expect(tagsOf(entries), ['Coast', 'Mystery']);
    });

    testWidgets('are removed, and the field stays open', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value('Tags, Coast'));
      await tap(tester, value(texts.removeTag('Coast')));
      expect(tagsOf(entries), isEmpty);
      expect(notice('Tag „Coast“ entfernt'), findsOneWidget);
      expect(hasFocus(tester, texts.columnTags), isTrue);

      await submit(tester);
      expect(value('Tags, ${texts.addValue}'), findsOneWidget);
    });

    testWidgets('are added with the keyboard', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tabTo(tester, 'Tags, Coast');
      await press(tester, LogicalKeyboardKey.enter);
      tester.testTextInput.enterText('Winter');
      await tester.pumpAndSettle();
      await submit(tester);
      expect(tagsOf(entries), ['Coast', 'Winter']);

      // Without another name, the field closes.
      await submit(tester);
      expect(focusedName(tester), 'Tags, Coast, Winter');
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      expect(tagsOf(entries), ['Coast']);
    });

    testWidgets('can be added again if they could not be saved', (
      tester,
    ) async {
      final entries = library()..saveError = StateError('broken');
      await open(tester, entries);
      await tap(tester, value('Tags, Coast'));
      await enter(tester, texts.columnTags, 'Winter');
      await submit(tester);
      expect(tagsOf(entries), ['Coast']);

      entries.saveError = null;
      await tap(tester, find.text(texts.retry));
      expect(tagsOf(entries), ['Coast', 'Winter']);
    });

    testWidgets('say why a name does not work', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value('Tags, Coast'));
      await enter(tester, texts.columnTags, 'x' * 51);
      await submit(tester);
      expect(inSheet(texts.tagTooLong), findsOneWidget);
      expect(textIn(tester, texts.columnTags), 'x' * 51);
      await clickBeside(tester);
      expect(refusal(texts.tagTooLong), findsOneWidget);
      expect(tagsOf(entries), ['Coast']);
    });
  });

  group('viewings', () {
    List<Day?> daysOf(FakeLibrary library) => [
      for (final viewing in library.viewingsOf[itemOf(library).id]!)
        viewing.completedOn,
    ];
    final before = Day(2025, 1, 2);

    testWidgets('are added and get their day in one go', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value(texts.addViewing));
      expect(daysOf(entries), [before, entries.today]);
      expect(notice('Durchgang vom 29.12.2026'), findsOneWidget);
      expect(hasFocus(tester, texts.columnWatchedOn), isTrue);
      expect(textIn(tester, texts.columnWatchedOn), '29.12.2026');

      await enter(tester, texts.columnWatchedOn, '24.12.');
      expect(inSheet('Donnerstag, 24. Dezember 2026'), findsOneWidget);
      await submit(tester);
      expect(daysOf(entries), [before, Day(2026, 12, 24)]);
      expect(notice('Durchgang vom 24.12.2026'), findsOneWidget);
      // Other statuses do not care (SPEC.md §2.3).
      expect(itemOf(entries).lastWatchedOn, Day(2026, 12, 27));

      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      expect(daysOf(entries), [before]);
    });

    testWidgets('get another day with the keyboard', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tabTo(tester, 'Durchgang, 02.01.2025');
      await press(tester, LogicalKeyboardKey.enter);
      tester.testTextInput.enterText('3.1.2025');
      await submit(tester);
      expect(daysOf(entries), [Day(2025, 1, 3)]);
      expect(focusedName(tester), 'Durchgang, 03.01.2025');
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      expect(daysOf(entries), [before]);
    });

    testWidgets('can get their day again if it could not be saved', (
      tester,
    ) async {
      final entries = library()..saveError = StateError('broken');
      await open(tester, entries);
      await tap(tester, value('Durchgang, 02.01.2025'));
      await enter(tester, texts.columnWatchedOn, '3.1.2025');
      await submit(tester);
      expect(daysOf(entries), [before]);

      entries.saveError = null;
      await tap(tester, find.text(texts.retry));
      expect(daysOf(entries), [Day(2025, 1, 3)]);
    });

    testWidgets('can have no day, but none in the future', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value('Durchgang, 02.01.2025'));
      await enter(tester, texts.columnWatchedOn, 'morgen');
      await submit(tester);
      expect(inSheet(texts.dayInFuture), findsOneWidget);
      expect(daysOf(entries), [before]);

      await tap(tester, value(texts.setWithoutDay));
      expect(daysOf(entries), [null]);
      expect(notice('Durchgang ohne Datum'), findsOneWidget);
      expect(value('Durchgang, ohne Datum'), findsOneWidget);
    });

    testWidgets('are removed', (tester) async {
      final entries = library();
      await open(tester, entries);
      await tap(tester, value('Durchgang entfernen, 02.01.2025'));
      expect(daysOf(entries), isEmpty);
      expect(notice('Durchgang entfernt'), findsOneWidget);
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      expect(daysOf(entries), [before]);
    });

    testWidgets('stay as they are if they cannot be saved', (tester) async {
      final entries = library()..saveError = StateError('broken');
      await open(tester, entries);
      await tap(tester, value(texts.addViewing));
      expect(daysOf(entries), [before]);
      expect(inSheet(find.byType(EntryField)), findsNothing);
      expect(find.text(texts.retry), findsOneWidget);
    });
  });

  group('the hint that something is out', () {
    for (final (name, type, status, date, title, detail) in [
      (
        'a movie',
        MediaType.movie,
        MediaStatus.watchlist,
        ReleaseDate(2026, 12, 20),
        'Der Film ist da',
        'seit 20.12.2026',
      ),
      (
        'a season',
        MediaType.series,
        MediaStatus.awaitingEpisodes,
        ReleaseDate(2026, 11),
        'Staffel 3 ist da',
        'Termin war November 2026',
      ),
    ]) {
      testWidgets('is there for $name until the user hides it', (tester) async {
        final entries = FakeLibrary()
          ..settings.remove(Setting.splitWide)
          ..add(
            _title,
            type: type,
            status: status,
            season: type == MediaType.series ? 3 : null,
            episode: type == MediaType.series ? 1 : null,
            releaseDate: date,
          );
        await open(tester, entries);
        expect(inSheet(title), findsOneWidget);
        expect(inSheet(detail), findsOneWidget);

        await tap(tester, value(texts.hideRelease));
        expect(find.byType(ReleaseHint), findsNothing);
        expect(itemOf(entries).releaseDate, date);
        expect(notice('Hinweis ausgeblendet'), findsOneWidget);
        await press(tester, LogicalKeyboardKey.keyZ, control: true);
        expect(find.byType(ReleaseHint), findsOneWidget);
      });
    }

    testWidgets('is not there before', (tester) async {
      await open(
        tester,
        FakeLibrary()
          ..settings.remove(Setting.splitWide)
          ..add(
            _title,
            status: MediaStatus.watchlist,
            releaseDate: ReleaseDate(2026, 12),
          ),
      );
      expect(find.byType(ReleaseHint), findsNothing);
    });
  });
}
