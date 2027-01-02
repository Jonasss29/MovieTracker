import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/item_sheet/browser_question.dart';
import 'package:movietracker/item_sheet/item_sheet.dart';
import 'package:movietracker/main_window/header.dart';
import 'package:movietracker/main_window/item_list.dart';
import 'package:movietracker/main_window/item_row.dart';
import 'package:movietracker/notice/notice_bar.dart';
import 'package:movietracker_core/movietracker_core.dart';

import 'fake_clipboard.dart';
import 'fake_library.dart';
import 'packed_font.dart';
import 'window_steps.dart';

const _link = 'https://films.example/watch/12?key=secret';

/// The first ones, in this order.
const _titles = ['Fog Island', 'Night Ferry', 'Salt Border'];

void main() {
  setUpAll(loadPackedFont);

  final sheet = find.byType(ItemSheet);
  Finder inSheet(Object what) => find.descendant(
    of: sheet,
    matching: what is Finder ? what : find.text('$what'),
  );
  Finder rowOf(String title) => find.ancestor(
    of: find.descendant(of: find.byType(ItemList), matching: find.text(title)),
    matching: find.byType(ItemRow),
  );
  String? openTitle(WidgetTester tester) => sheet.evaluate().isEmpty
      ? null
      : tester.widget<ItemSheet>(sheet).entry?.item.title;
  String? selectedTitle(WidgetTester tester) => tester
      .widgetList<ItemRow>(find.byType(ItemRow, skipOffstage: false))
      .where((row) => row.isSelected)
      .firstOrNull
      ?.entry
      .item
      .title;
  bool hasFocus(WidgetTester tester) =>
      tester.widget<ItemSheet>(sheet).focus.hasFocus;

  bool isOn(WidgetTester tester, String name) =>
      tester
          .getSemantics(inSheet(named(name)))
          .flagsCollection
          .isToggled
          .toBoolOrNull() ??
      false;

  FakeLibrary library() => FakeLibrary(_titles.reversed);
  FakeLibrary splitLibrary() => library()..settings.remove(Setting.splitWide);

  group('a click on an entry', () {
    testWidgets('opens it above the list', (tester) async {
      await startApp(tester, library());
      expect(sheet, findsNothing);

      await tap(tester, rowOf('Night Ferry'));
      expect(openTitle(tester), 'Night Ferry');
      expect(selectedTitle(tester), 'Night Ferry');
      // The list is as wide as before.
      expect(tester.getSize(find.byType(ItemList)).width, wideWindow.width);

      await tester.tapAt(tester.getTopLeft(rowOf('Salt Border')) + _inside);
      await tester.pumpAndSettle();
      expect(openTitle(tester), 'Salt Border');
    });

    testWidgets('opens it instead of the list in a narrow window', (
      tester,
    ) async {
      await startApp(tester, library(), size: narrowWindow);
      await tap(tester, rowOf('Night Ferry'));

      expect(tester.getSize(sheet), narrowWindow);
      // Screen readers and the keyboard only find the entry.
      expect(find.semantics.byLabel(texts.newTitle), findsNothing);
      expect(find.semantics.byLabel(texts.copyLink), findsNothing);
      expect(find.semantics.byLabel(texts.paste), findsOne);
      for (var i = 0; i < 5; i++) {
        await press(tester, LogicalKeyboardKey.tab);
        expect(hasFocus(tester), isTrue);
      }
    });

    testWidgets('leaves it open when the same one is clicked again', (
      tester,
    ) async {
      await startApp(tester, library());
      for (var i = 0; i < 2; i++) {
        await tester.tapAt(tester.getTopLeft(rowOf('Night Ferry')) + _inside);
        await tester.pumpAndSettle();
        expect(openTitle(tester), 'Night Ferry');
      }
    });
  });

  group('the keyboard', () {
    for (final key in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
    ]) {
      testWidgets('opens with ${key.keyLabel} and closes with Esc', (
        tester,
      ) async {
        for (final size in [wideWindow, mediumWindow, narrowWindow]) {
          await tester.pumpWidget(const SizedBox());
          await startApp(tester, library(), size: size);
          await press(tester, LogicalKeyboardKey.arrowDown);
          await press(tester, key);
          expect(openTitle(tester), 'Night Ferry');
          expect(hasFocus(tester), isTrue);

          await press(tester, LogicalKeyboardKey.escape);
          expect(sheet, findsNothing);
          expect(selectedTitle(tester), 'Night Ferry');
          // And the list goes on with the keys.
          await press(tester, LogicalKeyboardKey.arrowDown);
          expect(selectedTitle(tester), 'Salt Border');
        }
      });
    }

    testWidgets('goes through the entries while one is open', (tester) async {
      for (final size in [wideWindow, narrowWindow]) {
        await tester.pumpWidget(const SizedBox());
        await startApp(tester, library(), size: size);
        await press(tester, LogicalKeyboardKey.enter);
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(openTitle(tester), 'Night Ferry');
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(openTitle(tester), 'Fog Island');
      }
    });

    testWidgets('presses a button that has the focus instead', (tester) async {
      await startApp(tester, library());
      await press(tester, LogicalKeyboardKey.tab);
      await press(tester, LogicalKeyboardKey.tab);
      await press(tester, LogicalKeyboardKey.enter);

      expect(sheet, findsNothing);
      expect(isSelected(tester, named(texts.movies)), isTrue);
    });

    testWidgets('does not change what the entry hides', (tester) async {
      await startApp(tester, library(), size: narrowWindow);
      await press(tester, LogicalKeyboardKey.enter);
      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.digit2, control: true);
      expect(openTitle(tester), 'Fog Island');

      await press(tester, LogicalKeyboardKey.escape);
      expect(isSelected(tester, named(texts.both)), isTrue);
      expect(selectedTitle(tester), 'Fog Island');
    });

    testWidgets('goes on in the list when another tab closes the entry', (
      tester,
    ) async {
      await startApp(
        tester,
        library()
          ..add('Fog Lights', status: MediaStatus.watchlist)
          ..add('Waves', status: MediaStatus.watchlist),
      );
      await press(tester, LogicalKeyboardKey.enter);
      expect(hasFocus(tester), isTrue);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(sheet, findsNothing);
      expect(selectedTitle(tester), 'Fog Lights');
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(selectedTitle(tester), 'Waves');
    });

    testWidgets('scrolls the entry, not the list, when it is there', (
      tester,
    ) async {
      final long = List.generate(200, (i) => 'line $i').join('\n');
      await startApp(
        tester,
        FakeLibrary()
          ..add('Salt Border')
          ..add('Night Ferry', details: long),
      );
      await press(tester, LogicalKeyboardKey.enter);
      final position = tester
          .state<ScrollableState>(inSheet(find.byType(Scrollable)).first)
          .position;
      await press(tester, LogicalKeyboardKey.pageDown);
      expect(position.pixels, greaterThan(300));
      expect(openTitle(tester), 'Night Ferry');
      await press(tester, LogicalKeyboardKey.pageUp);
      expect(position.pixels, 0);

      // Another entry begins at its top.
      await press(tester, LogicalKeyboardKey.pageDown);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(openTitle(tester), 'Night Ferry');
      expect(position.pixels, 0);
    });
  });

  group('an entry above the list closes', () {
    Future<void> expectClosedBy(
      WidgetTester tester,
      Future<void> Function() close,
    ) async {
      await startApp(
        tester,
        library()..add('Fog Lights', status: MediaStatus.watchlist),
      );
      await tap(tester, rowOf('Night Ferry'));
      expect(sheet, findsOneWidget);
      await close();
      expect(sheet, findsNothing);
      await press(tester, LogicalKeyboardKey.enter);
      expect(sheet, findsOneWidget);
    }

    testWidgets('with its button', (tester) async {
      await expectClosedBy(tester, () => tap(tester, named(texts.closeEntry)));
    });

    testWidgets('with another tab', (tester) async {
      await expectClosedBy(
        tester,
        () => tap(tester, tabNamed(texts.statusWatchlist, 1)),
      );
    });

    testWidgets('with a filter', (tester) async {
      await expectClosedBy(tester, () => tap(tester, named(texts.movies)));
    });

    testWidgets('when it does not exist anymore', (tester) async {
      final entries = library();
      await startApp(tester, entries);
      await tap(tester, rowOf('Night Ferry'));
      entries.items.removeWhere((item) => item.title == 'Night Ferry');
      entries.change('Fog Island', (item) => item.copyWith(favorite: true));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(selectedTitle(tester), 'Salt Border');
    });
  });

  group('a split window', () {
    testWidgets('is there from the start if it is wide', (tester) async {
      await startApp(tester, splitLibrary());
      expect(openTitle(tester), 'Fog Island');
      expect(
        tester.getTopRight(find.byType(ItemList)).dx,
        lessThan(tester.getTopLeft(sheet).dx + 1),
      );

      // The entry follows the selection.
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(openTitle(tester), 'Night Ferry');
      await tap(tester, rowOf('Salt Border'));
      expect(openTitle(tester), 'Salt Border');
      expect(hasFocus(tester), isFalse);
    });

    testWidgets('says if there is nothing to show', (tester) async {
      await startApp(tester, FakeLibrary()..settings.remove(Setting.splitWide));
      expect(inSheet(texts.noEntrySelected), findsOneWidget);
      // Which is why the key has nothing to open.
      await press(tester, LogicalKeyboardKey.enter);
      expect(hasFocus(tester), isFalse);
    });

    testWidgets('keeps the entry when Esc goes back to the list', (
      tester,
    ) async {
      await startApp(tester, splitLibrary());
      await press(tester, LogicalKeyboardKey.enter);
      expect(hasFocus(tester), isTrue);
      await press(tester, LogicalKeyboardKey.escape);
      expect(hasFocus(tester), isFalse);
      expect(sheet, findsOneWidget);
      await press(tester, LogicalKeyboardKey.escape);
      expect(sheet, findsOneWidget);
    });

    testWidgets('is switched in the header or in the entry', (tester) async {
      final entries = splitLibrary();
      await startApp(tester, entries);
      await tap(tester, named(texts.splitWindow));
      expect(sheet, findsNothing);
      expect(entries.settings[Setting.splitWide], 'false');

      await tap(tester, named(texts.splitWindow));
      expect(sheet, findsOneWidget);
      expect(entries.settings[Setting.splitWide], 'true');

      await tap(tester, named(texts.unsplitWindow));
      expect(sheet, findsNothing);
      expect(entries.settings[Setting.splitWide], 'false');
      // The keys still work.
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(selectedTitle(tester), 'Night Ferry');
    });

    testWidgets('keeps an entry that was open above the list', (tester) async {
      await startApp(tester, library());
      await tap(tester, rowOf('Night Ferry'));
      await tap(tester, named(texts.splitWindow));
      expect(openTitle(tester), 'Night Ferry');
      expect(named(texts.unsplitWindow), findsOneWidget);
    });

    testWidgets('is remembered for every size of the window', (tester) async {
      final entries = splitLibrary();
      await startApp(tester, entries);
      await resize(tester, _splittableWindow);
      expect(sheet, findsNothing);
      await tap(tester, named(texts.splitWindow));
      expect(sheet, findsOneWidget);
      await resize(tester, wideWindow);
      await tap(tester, named(texts.splitWindow));
      expect(sheet, findsNothing);
      await resize(tester, _splittableWindow);
      expect(sheet, findsOneWidget);

      // Also for the next time.
      expect(entries.settings[Setting.splitWide], 'false');
      expect(entries.settings[Setting.splitMedium], 'true');
      await tester.pumpWidget(const SizedBox());
      await startApp(tester, entries, size: _splittableWindow);
      expect(sheet, findsOneWidget);
    });

    testWidgets('needs enough room for the list', (tester) async {
      final entries = library()..settings[Setting.splitMedium] = 'true';
      await startApp(tester, entries, size: const Size(812, 700));
      expect(sheet, findsOneWidget);
      expect(tester.getSize(find.byType(ItemList)).width, 400);

      await resize(tester, const Size(811, 700));
      expect(sheet, findsNothing);
      expect(named(texts.splitWindow), findsNothing);
      await resize(tester, const Size(812, 700));
      expect(sheet, findsOneWidget);
    });

    testWidgets('leaves room for the switch between movies and series', (
      tester,
    ) async {
      for (final width in [1000.0, 1012.0, 1111.0, 1112.0]) {
        await tester.pumpWidget(const SizedBox());
        await startApp(tester, splitLibrary(), size: Size(width, 700));
        final name = find.descendant(
          of: find.byType(Header),
          matching: find.text(texts.seriesPlural),
        );
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(of: name, matching: find.byType(RichText)),
        );
        expect(
          text.size.width,
          greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity)),
          reason: '$width',
        );
      }
    });

    testWidgets('leaves the list where it was', (tester) async {
      await startApp(
        tester,
        FakeLibrary([for (var i = 99; i >= 0; i--) 'Title $i']),
      );
      for (var i = 0; i < 60; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      }
      await tester.pumpAndSettle();
      final before = tester.getTopLeft(rowOf('Title 60'));
      await tap(tester, named(texts.splitWindow));
      expect(tester.getTopLeft(rowOf('Title 60')), before);
    });

    testWidgets('works even if it cannot be remembered', (tester) async {
      final entries = splitLibrary()
        ..saveError = const StorageException(StorageProblem.diskFull);
      await startApp(tester, entries);
      await tap(tester, named(texts.splitWindow));
      expect(sheet, findsNothing);
      expect(find.text(texts.settingNotSaved(texts.diskFull)), findsOneWidget);

      entries.saveError = null;
      await tap(tester, named(texts.retry));
      expect(entries.settings[Setting.splitWide], 'false');
      expect(sheet, findsNothing);
    });

    testWidgets('keeps an entry that leaves the tab', (tester) async {
      final entries = splitLibrary();
      await startApp(tester, entries);
      await press(tester, LogicalKeyboardKey.arrowDown);
      void leave() => entries.change(
        'Night Ferry',
        (item) => item.copyWith(status: MediaStatus.paused),
      );

      leave();
      await tester.pumpAndSettle();
      expect(openTitle(tester), 'Night Ferry');
      expect(selectedTitle(tester), isNull);

      // The arrow keys go on from where it was.
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(selectedTitle(tester), 'Salt Border');

      await tap(tester, tabNamed(texts.statusPaused, 1));
      expect(openTitle(tester), 'Night Ferry');
      entries.change(
        'Night Ferry',
        (item) => item.copyWith(status: MediaStatus.watching),
      );
      await tester.pumpAndSettle();
      expect(openTitle(tester), 'Night Ferry');
      await tap(tester, tabNamed(texts.statusWatching, 3));
      await press(tester, LogicalKeyboardKey.home);
      await press(tester, LogicalKeyboardKey.arrowDown);
      leave();
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(selectedTitle(tester), 'Fog Island');
    });

    testWidgets('goes to the next entry when the one that has left closes', (
      tester,
    ) async {
      for (final close in [
        () => tap(tester, named(texts.unsplitWindow)),
        () async {
          // Too narrow to be split.
          tester.view.physicalSize = mediumWindow;
          await tester.pumpAndSettle();
        },
        () async {
          await press(tester, LogicalKeyboardKey.arrowRight);
          await press(tester, LogicalKeyboardKey.arrowLeft);
        },
      ]) {
        await tester.pumpWidget(const SizedBox());
        final entries = splitLibrary();
        await startApp(tester, entries);
        await press(tester, LogicalKeyboardKey.arrowDown);
        entries.change(
          'Night Ferry',
          (item) => item.copyWith(status: MediaStatus.paused),
        );
        await tester.pumpAndSettle();
        expect(openTitle(tester), 'Night Ferry');

        await close();
        expect(selectedTitle(tester), 'Salt Border');
      }
    });

    testWidgets('has the Tab key end in the entry', (tester) async {
      await startApp(
        tester,
        splitLibrary()
          ..change('Fog Island', (item) => item.copyWith(link: () => _link)),
      );
      final list = tester.widget<ItemList>(find.byType(ItemList)).focus;
      for (var i = 0; i < 40 && !list.hasFocus; i++) {
        await press(tester, LogicalKeyboardKey.tab);
        expect(hasFocus(tester), isFalse);
      }
      expect(list.hasFocus, isTrue);

      final order = <String>[];
      for (var i = 0; i < 17; i++) {
        await press(tester, LogicalKeyboardKey.tab);
        expect(hasFocus(tester), isTrue);
        order.add(focusedName(tester));
      }
      expect(order, [
        texts.addYear,
        texts.favorite,
        texts.unsplitWindow,
        'Fog Island',
        'Stand, Keine Position',
        'Link, films.example',
        texts.copyLink,
        texts.paste,
        texts.openLink,
        'Notiz, Hinzufügen',
        'Status, Schaue ich',
        'Note, Hinzufügen',
        'Tags, Hinzufügen',
        'Zuletzt, Datum eintragen',
        texts.addViewing,
        'Typ, Film',
        'Sonstiges, Hinzufügen',
      ]);
    });
  });

  group('opening the link', () {
    final question = find.byType(BrowserQuestion);
    Finder answer(String label) =>
        find.descendant(of: question, matching: find.text(label));

    void testDesktop(
      String description,
      Future<void> Function(WidgetTester tester, FakeClipboard system) test,
    ) => testWidgets(
      description,
      (tester) => test(tester, FakeClipboard(tester.binding)),
      variant: TargetPlatformVariant.desktop(),
    );

    /// Two entries, the first one is there with its link.
    Future<FakeLibrary> start(WidgetTester tester, {Size? size}) async {
      final entries = FakeLibrary()
        ..settings.remove(Setting.splitWide)
        ..add('Salt Border', link: 'https://cinema.example/7')
        ..add('Night Ferry', link: _link);
      // The older one comes first.
      entries.items.sort((a, b) => a.title.compareTo(b.title));
      await startApp(tester, entries, size: size ?? wideWindow);
      if (size != null) await press(tester, LogicalKeyboardKey.enter);
      expect(openTitle(tester), 'Night Ferry');
      return entries;
    }

    testDesktop('explains the browser once', (tester, system) async {
      final entries = await start(tester);
      await tap(tester, inSheet(texts.openLink));
      expect(question, findsOneWidget);
      expect(system.opened, isEmpty);

      await tap(tester, answer(texts.openLink));
      expect(question, findsNothing);
      expect(system.opened, [_link]);

      await tap(tester, inSheet(texts.openLink));
      expect(question, findsNothing);
      expect(system.opened, [_link, _link]);

      // Also after the next start.
      await tester.pumpWidget(const SizedBox());
      await startApp(tester, entries);
      await tap(tester, inSheet(texts.openLink));
      expect(system.opened, hasLength(3));
    });

    testDesktop('works with the keyboard', (tester, system) async {
      await start(tester);
      await press(tester, LogicalKeyboardKey.enter);
      await tabTo(tester, texts.openLink);
      // Whoever holds the key has not read the question yet.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(question, findsOneWidget);
      expect(system.opened, isEmpty);

      await press(tester, LogicalKeyboardKey.enter);
      expect(system.opened, [_link]);
      // The focus is where it was before the question.
      await press(tester, LogicalKeyboardKey.enter);
      expect(system.opened, [_link, _link]);
    });

    for (final (name, close) in <(String, Future<void> Function(WidgetTester))>[
      ('"${texts.cancel}"', (tester) => tap(tester, named(texts.cancel))),
      ('Esc', (tester) => press(tester, LogicalKeyboardKey.escape)),
      (
        'copying instead',
        (tester) => press(tester, LogicalKeyboardKey.keyC, control: true),
      ),
      (
        'another entry',
        (tester) => press(tester, LogicalKeyboardKey.arrowDown),
      ),
      ('a smaller window', (tester) => resize(tester, narrowWindow)),
    ]) {
      testDesktop('is given up with $name', (tester, system) async {
        final entries = await start(tester);
        await tap(tester, inSheet(texts.openLink));
        expect(question, findsOneWidget);
        await close(tester);
        expect(question, findsNothing);
        expect(system.opened, isEmpty);
        expect(entries.settings[Setting.browserExplained], isNull);

        // The keys still work, and the next time it asks again.
        await resize(tester, wideWindow);
        final before = openTitle(tester);
        await press(
          tester,
          before == 'Night Ferry'
              ? LogicalKeyboardKey.arrowDown
              : LogicalKeyboardKey.arrowUp,
        );
        expect(openTitle(tester), isNot(before));
        await tap(tester, inSheet(texts.openLink));
        expect(question, findsOneWidget);
      });
    }

    testDesktop('leaves the entry open with Esc', (tester, system) async {
      for (final size in [mediumWindow, narrowWindow]) {
        await tester.pumpWidget(const SizedBox());
        await start(tester, size: size);
        await tap(tester, inSheet(texts.openLink));
        await press(tester, LogicalKeyboardKey.escape);
        expect(question, findsNothing);
        expect(sheet, findsOneWidget);
        await press(tester, LogicalKeyboardKey.escape);
        expect(sheet, findsNothing);
      }
    });

    testDesktop('shows the whole question in a low window', (
      tester,
      system,
    ) async {
      await start(tester, size: const Size(420, 330));
      await tester.ensureVisible(inSheet(texts.openLink));
      await tap(tester, inSheet(texts.openLink));
      expect(answer(texts.openLink).hitTestable(), findsOneWidget);
      expect(answer(texts.cancel).hitTestable(), findsOneWidget);
    });

    testDesktop('says if it has not worked', (tester, system) async {
      final entries = await start(tester);
      entries.settings[Setting.browserExplained] = 'true';
      system.hasBrowser = false;
      await tap(tester, inSheet(texts.openLink));
      expect(find.text(texts.linkNotOpened), findsOneWidget);

      await tap(tester, named(texts.copyLinkInstead));
      expect(system.text, _link);
      expect(find.text(texts.linkNotOpened), findsNothing);

      system.hasBrowser = true;
      await tap(tester, inSheet(texts.openLink));
      expect(system.opened, [_link]);
    });

    testDesktop('works even if nothing can be saved', (tester, system) async {
      final entries = await start(tester);
      entries.saveError = const StorageException(StorageProblem.diskFull);
      await tap(tester, inSheet(texts.openLink));
      await tap(tester, answer(texts.openLink));
      await tap(tester, inSheet(texts.openLink));
      expect(system.opened, [_link, _link]);
    });
  });

  group('the page', () {
    Future<void> open(WidgetTester tester, FakeLibrary library) async {
      await startApp(tester, library..settings.remove(Setting.splitWide));
      await press(tester, LogicalKeyboardKey.arrowLeft);
    }

    testWidgets('shows everything that is known', (tester) async {
      await open(
        tester,
        FakeLibrary()..add(
          'Salt Border',
          type: MediaType.series,
          status: MediaStatus.paused,
          year: 2019,
          season: 2,
          episode: 5,
          positionSeconds: 1421,
          ratingTenths: 85,
          favorite: true,
          note: 'with Alex',
          details: 'first line\nsecond line',
          link: _link,
          lastWatchedOn: Day(2026, 12, 27),
          statusChangedAt: DateTime(2026, 12, 20, 12),
          tags: ['Coast', 'Mystery'],
          watchedOn: [null, Day(2025, 1, 2)],
        ),
      );

      for (final text in [
        'Salt Border',
        '2019',
        'Staffel 2, Folge 5 · 0:23:41',
        'films.example',
        'with Alex',
        '8,5',
        'Coast',
        'Mystery',
        '27.12.2026  vor 2 Tagen',
        '02.01.2025',
        'ohne Datum',
        'first line\nsecond line',
        'Pausiert seit 20.12.2026',
      ]) {
        expect(inSheet(text), findsOneWidget, reason: text);
      }
      expect(isOn(tester, texts.favorite), isTrue);
      // The newest one comes first.
      expect(
        tester.getTopLeft(inSheet('02.01.2025')).dx,
        lessThan(tester.getTopLeft(inSheet('ohne Datum')).dx),
      );
    });

    testWidgets('has room for the names of all values', (tester) async {
      await open(
        tester,
        FakeLibrary()
          ..add('Salt Border', releaseDate: ReleaseDate(2026, 12, 20))
          ..change(
            'Salt Border',
            (item) => item.copyWith(status: MediaStatus.awaitingEpisodes),
          ),
      );
      double heightOf(String name) => tester.getSize(inSheet(name)).height;
      for (final name in [
        texts.releasedOn,
        texts.lastWatched,
        texts.viewings,
        texts.fieldDetails,
      ]) {
        expect(heightOf(name), heightOf(texts.fieldNote), reason: name);
      }
    });

    testWidgets('lets the user fill in what is not known', (tester) async {
      for (final (status, hasDate, isWatchedSomeDay) in [
        (MediaStatus.watching, false, true),
        // Nobody has watched it yet.
        (MediaStatus.watchlist, true, false),
        (MediaStatus.awaitingEpisodes, true, true),
        // The viewings say it.
        (MediaStatus.watched, false, false),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await open(
          tester,
          FakeLibrary()
            ..add('Salt Border', type: MediaType.series, status: status),
        );
        Matcher isThere(bool value) => value ? findsOneWidget : findsNothing;
        for (final (text, matcher) in [
          (texts.addYear, findsOneWidget),
          (texts.withoutLink, findsOneWidget),
          // Note, rating, tags and everything else.
          (texts.addValue, findsNWidgets(4)),
          (texts.addViewing, findsOneWidget),
          (texts.addReleaseDate, isThere(hasDate)),
          (texts.addDay, isThere(isWatchedSomeDay)),
        ]) {
          expect(inSheet(text), matcher, reason: '$text, $status');
        }
      }
    });

    for (final (name, status, season, episode, position, type, text) in [
      (
        'a movie',
        MediaStatus.watching,
        null,
        null,
        3600,
        MediaType.movie,
        '1:00:00',
      ),
      (
        'a movie without a position',
        MediaStatus.watching,
        null,
        null,
        null,
        MediaType.movie,
        texts.noPosition,
      ),
      (
        'a title for later',
        MediaStatus.watchlist,
        null,
        null,
        null,
        MediaType.movie,
        texts.notStarted,
      ),
      (
        'a series without an episode',
        MediaStatus.watching,
        null,
        null,
        null,
        MediaType.series,
        texts.notStarted,
      ),
      (
        'what is done',
        MediaStatus.watched,
        null,
        null,
        null,
        MediaType.movie,
        texts.completelyWatched,
      ),
      (
        'a series that waits for a season',
        MediaStatus.awaitingEpisodes,
        3,
        1,
        null,
        MediaType.series,
        'Wartet auf Staffel 3',
      ),
      (
        'a series that waits for an episode',
        MediaStatus.awaitingEpisodes,
        3,
        4,
        null,
        MediaType.series,
        'Wartet auf Staffel 3, Folge 4',
      ),
      (
        'a series that waits for anything',
        MediaStatus.awaitingEpisodes,
        null,
        null,
        null,
        MediaType.series,
        texts.waitsForEpisodes,
      ),
    ]) {
      testWidgets('says how far the user is: $name', (tester) async {
        await open(
          tester,
          FakeLibrary()..add(
            'Salt Border',
            type: type,
            status: status,
            season: season,
            episode: episode,
            positionSeconds: position,
          ),
        );
        expect(inSheet(text), findsOneWidget);
      });
    }

    testWidgets('names the release date after what is still to come', (
      tester,
    ) async {
      for (final (status, date, name) in [
        (MediaStatus.watchlist, ReleaseDate(2027, 3), texts.fieldReleased),
        (
          MediaStatus.awaitingEpisodes,
          ReleaseDate(2027, 3),
          texts.fieldContinues,
        ),
        (MediaStatus.watchlist, ReleaseDate(2026, 11), texts.releasedOn),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await open(
          tester,
          FakeLibrary()..add(
            'Salt Border',
            type: MediaType.series,
            status: status,
            releaseDate: date,
          ),
        );
        expect(inSheet(name), findsOneWidget);
      }
    });

    testWidgets('only shows all of the link below the pointer', (tester) async {
      await open(tester, FakeLibrary()..add('Salt Border', link: _link));
      expect(find.textContaining('secret'), findsNothing);
      expect(named(RegExp('secret')), findsNothing);

      final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(pointer.removePointer);
      await pointer.addPointer(
        location: tester.getCenter(inSheet('films.example')),
      );
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text(_link), findsOneWidget);
    });

    testWidgets('has buttons for the link', (tester) async {
      final clipboard = FakeClipboard(tester.binding)
        ..text = 'https://cinema.example/7';
      final entries = FakeLibrary()..add('Salt Border');
      await open(tester, entries);
      expect(inSheet(texts.copyLink), findsNothing);

      await tap(tester, inSheet(texts.paste));
      expect(entries.items.single.link, 'https://cinema.example/7');
      expect(inSheet('cinema.example'), findsOneWidget);

      clipboard.text = null;
      await tap(tester, inSheet(texts.copyLink));
      expect(clipboard.text, 'https://cinema.example/7');
      expect(
        find.descendant(
          of: find.byType(NoticeBar),
          matching: find.text(texts.linkCopied('Salt Border')),
        ),
        findsOneWidget,
      );
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('can be pressed in every size', (tester) async {
      for (final (size, smallest) in [
        (wideWindow, 24.0),
        (narrowWindow, 36.0),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await startApp(
          tester,
          FakeLibrary()..add('Salt Border', link: _link),
          size: size,
        );
        await press(tester, LogicalKeyboardKey.enter);
        final buttons = inSheet(find.byType(GestureDetector))
            .evaluate()
            .where((it) => (it.widget as GestureDetector).onTap != null);
        expect(buttons, hasLength(17));
        for (final button in buttons) {
          expect(button.size!.shortestSide, greaterThanOrEqualTo(smallest));
        }
      }
    });
  });
}

/// On the row, but not below the entry.
const _inside = Offset(30, 20);

/// Medium, but with room for both.
const _splittableWindow = Size(900, 700);

Future<void> resize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  await tester.pumpAndSettle();
}
