import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/app.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/item_sheet/browser_question.dart';
import 'package:movietracker/item_sheet/item_editor.dart';
import 'package:movietracker/item_sheet/item_sheet.dart';
import 'package:movietracker/item_sheet/open_fields.dart';
import 'package:movietracker/item_sheet/release_hint.dart';
import 'package:movietracker/item_sheet/value_button.dart';
import 'package:movietracker/main_window/item_row.dart';
import 'package:movietracker/main_window/list_filters.dart';
import 'package:movietracker/main_window/media_tab.dart';
import 'package:movietracker/new_title/new_title_form.dart';
import 'package:movietracker/new_title/new_title_window.dart';
import 'package:movietracker/notice/notice_bar.dart';
import 'package:movietracker/start/start_error_screen.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker/widgets/choice_button.dart';
import 'package:movietracker/widgets/entry_field.dart';
import 'package:movietracker/widgets/pressable.dart';
import 'package:movietracker_core/movietracker_core.dart';

import 'fake_library.dart';
import 'fake_window.dart';
import 'packed_font.dart';
import 'pseudo_language.dart';
import 'window_steps.dart' show press;

const _sizes = {
  'a normal window': (Size(1280, 800), 1.0),
  'a medium window': (Size(600, 600), 1.0),
  'a window that can just be split': (Size(812, 600), 1.0),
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

        testWidgets('has room for an entry', (tester) async {
          const details = 'first line\nsecond line';
          const link = 'https://a-very-long-name.of-a-computer.example/12';
          final others = FakeLibrary()
            ..settings[Setting.splitWide] = 'true'
            ..settings[Setting.splitMedium] = 'true';
          for (final status in MediaStatus.values) {
            others.add(
              title,
              type: MediaType.series,
              status: status,
              year: 2026,
              season: 1234,
              episode: 1234,
              positionSeconds: 359999,
              ratingTenths: 100,
              favorite: true,
              note: note,
              details: details,
              link: link,
              lastWatchedOn: Day(2026, 12, 2),
              releaseDate: ReleaseDate(2027, 9, 29),
              tags: tags,
              watchedOn: [null, Day(2024, 1, 2), Day(2025, 1, 2)],
            );
          }
          others
            // Nothing but what every entry has.
            ..add('Fog Island')
            ..add('x' * 300, note: 'y' * 500, tags: ['z' * 50])
            ..add('Waves ' * 50, details: link * 40);
          final everything = {
            ...content,
            details,
            link,
            'a-very-long-name.of-a-computer.example',
            'Fog Island',
            'x' * 300,
            'y' * 500,
            'z' * 50,
            'Waves ' * 50,
            link * 40,
          };
          await start(tester, window, () async => others);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          for (final _ in others.items) {
            await tester.pumpAndSettle();
            expect(find.byType(ItemSheet), findsOneWidget);
            expectOnlyPseudoLanguage(tester, content: everything);
            await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
            await tester.pumpAndSettle();
            expectOnlyPseudoLanguage(tester, content: everything);
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          }
        });

        group('while the user changes it', () {
          const link = 'https://a-very-long-name.of-a-computer.example/12';
          final entry = {
            ...content,
            link,
            'films.example',
            'a-very-long-name.of-a-computer.example',
            'first line\nsecond line',
          };

          /// Opens an entry that waits for its next episode.
          Future<(ItemEditor, FakeLibrary)> open(WidgetTester tester) async {
            final library = FakeLibrary()
              ..settings[Setting.splitWide] = 'true'
              ..settings[Setting.splitMedium] = 'true'
              ..add(
                title,
                type: MediaType.series,
                status: MediaStatus.awaitingEpisodes,
                year: 2026,
                season: 1234,
                episode: 1234,
                ratingTenths: 100,
                note: note,
                details: 'first line\nsecond line',
                link: link,
                lastWatchedOn: Day(2026, 12, 2),
                releaseDate: ReleaseDate(2026, 12, 20),
                tags: tags,
                watchedOn: [null, Day(2024, 1, 2)],
              );
            await start(tester, window, () async => library);
            await press(tester, LogicalKeyboardKey.arrowLeft);
            await press(tester, LogicalKeyboardKey.enter);
            final sheet = tester.widget<ItemSheet>(find.byType(ItemSheet));
            return (sheet.editor, library);
          }

          TaggedItem shown(WidgetTester tester) =>
              tester.widget<ItemSheet>(find.byType(ItemSheet)).entry!;

          Future<void> openValue(
            WidgetTester tester,
            ItemEditor editor,
            SheetValue value,
          ) async {
            final entry = shown(tester);
            editor.open(entry, value, viewing: entry.viewings.last);
            await tester.pumpAndSettle();
            expect(editor.focusOf(editor.fields.first).hasFocus, isTrue);
          }

          /// Into all open fields, and the caret is at the end.
          void type(ItemEditor editor, String text) {
            for (final field in editor.fields) {
              editor.controllerOf(field).value = TextEditingValue(
                text: text,
                selection: TextSelection.collapsed(offset: text.length),
              );
              editor.textChanged(field);
            }
          }

          testWidgets('has room for every field', (tester) async {
            final (editor, library) = await open(tester);
            final hint = find.byType(ReleaseHint);
            expect(hint, findsOneWidget);
            expectOnlyPseudoLanguage(tester, content: entry);

            for (final status in [
              MediaStatus.awaitingEpisodes,
              // Here, the episode has a position.
              MediaStatus.watching,
            ]) {
              library.change(title, (item) => item.copyWith(status: status));
              await tester.pumpAndSettle();
              for (final value in SheetValue.values) {
                if (value == SheetValue.releaseDate &&
                    !hasReleaseDate(status)) {
                  continue;
                }
                await openValue(tester, editor, value);
                final texts = {
                  for (final field in editor.fields) editor.textOf(field),
                };
                expect(
                  find.descendant(
                    of: find.byType(OpenFields),
                    matching: find.byType(EntryField),
                  ),
                  findsNWidgets(editor.fields.length),
                );
                expectOnlyPseudoLanguage(tester, content: {...entry, ...texts});
                // Without its text, there is an example.
                for (final field in editor.fields) {
                  editor.controllerOf(field).clear();
                  editor.textChanged(field);
                }
                await tester.pumpAndSettle();
                expectOnlyPseudoLanguage(tester, content: entry);
                editor.cancel();
                await tester.pumpAndSettle();
              }
            }
          });

          testWidgets('has room for what can be wrong', (tester) async {
            final (editor, _) = await open(tester);
            for (final (value, text) in [
              (SheetValue.title, ''),
              (SheetValue.title, 'x' * 301),
              (SheetValue.year, '1700'),
              (SheetValue.progress, ''),
              (SheetValue.progress, 'x'),
              (SheetValue.link, 'films.example'),
              (SheetValue.link, 'https://films.example/${'x' * 4096}'),
              (SheetValue.note, 'x' * 501),
              (SheetValue.releaseDate, '31.2.'),
              (SheetValue.rating, '11'),
              (SheetValue.tags, 'x' * 51),
              (SheetValue.lastWatched, 'x'),
              (SheetValue.lastWatched, '1.1.2030'),
              (SheetValue.viewing, '1.1.2030'),
              (SheetValue.details, 'x' * 20001),
            ]) {
              final wrong = '$value, ${text.characters.take(20)}';
              await openValue(tester, editor, value);
              final count = editor.fields.length;
              type(editor, text);
              await editor.submit();
              await tester.pumpAndSettle();
              final problems = find.byType(ProblemText);
              expect(problems, findsNWidgets(count), reason: wrong);
              expectOnlyPseudoLanguage(tester, content: {...entry, text});
              // Moves into view without any help.
              expect(
                problems.first.hitTestable(),
                findsOneWidget,
                reason: wrong,
              );

              // The hint at the bottom says the same.
              await editor.leave();
              await tester.pumpAndSettle();
              expect(problems, findsNothing);
              expect(find.byType(NoticeBar), findsOneWidget);
              expectOnlyPseudoLanguage(tester, content: {...entry, text});
            }
          });

          testWidgets('has room for what has changed', (tester) async {
            final (editor, _) = await open(tester);
            final changed = {...entry, 'x' * 300, 'x' * 50};
            for (final (value, text) in [
              (SheetValue.title, 'x' * 300),
              (SheetValue.year, '2027'),
              (SheetValue.progress, '9999'),
              (SheetValue.link, ''),
              (SheetValue.note, 'another note'),
              (SheetValue.releaseDate, '24.12.2026'),
              (SheetValue.rating, ''),
              (SheetValue.tags, 'x' * 50),
              (SheetValue.lastWatched, '24.12.2026'),
              (SheetValue.viewing, '24.12.2026'),
              (SheetValue.details, 'another line'),
            ]) {
              await openValue(tester, editor, value);
              type(editor, text);
              await editor.submit();
              await tester.pumpAndSettle();
              expect(find.byType(OpenFields), findsNothing, reason: '$value');
              expectOnlyPseudoLanguage(tester, content: {...changed, text});
              final undo = find.descendant(
                of: find.byType(NoticeBar),
                matching: find.byType(TextAction),
              );
              expect(undo.hitTestable(), findsOneWidget, reason: '$value');
              await tester.tap(undo);
              await tester.pumpAndSettle();
            }
          });

          testWidgets('has room for the menus', (tester) async {
            await open(tester);
            for (final name in ['Ståtüs', 'Typ']) {
              final button = find.byWidgetPredicate(
                (widget) =>
                    widget is ValueButton && widget.label.startsWith('[$name'),
              );
              await tester.ensureVisible(button);
              await tester.pumpAndSettle();
              await tester.tap(button);
              await tester.pumpAndSettle();
              expect(Navigator.of(tester.element(button)).canPop(), isTrue);
              expectOnlyPseudoLanguage(tester, content: entry);
              await press(tester, LogicalKeyboardKey.escape);
            }
          });
        });

        testWidgets('has room for the question about the browser', (
          tester,
        ) async {
          final library = FakeLibrary()
            ..settings[Setting.splitWide] = 'true'
            ..settings[Setting.splitMedium] = 'true'
            ..add(title, link: 'https://films.example/12');
          await start(tester, window, () async => library);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          final button = find.byWidgetPredicate(
            (widget) => widget is SecondaryButton && widget.glyph == Glyph.open,
          );
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(find.byType(BrowserQuestion), findsOneWidget);
          expectOnlyPseudoLanguage(
            tester,
            content: {title, 'films.example', 'https://films.example/12'},
          );

          // No runner opens anything in a test.
          await tester.tap(
            find.descendant(
              of: find.byType(BrowserQuestion),
              matching: find.byType(PrimaryButton),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(NoticeBar), findsOneWidget);
          expectOnlyPseudoLanguage(
            tester,
            content: {title, 'films.example', 'https://films.example/12'},
          );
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

      group('with the window for a new title', () {
        const title = 'Salt Border and the Night Ferry 2049';
        const tags = ['a tag with a very long name of 50 characters, yes', 'b'];
        const entered = {
          ItemField.title: title,
          ItemField.season: '12',
          ItemField.episode: '124',
          ItemField.position: '99:59:59',
          ItemField.rating: '10',
          ItemField.releaseDate: '30.9.2027',
          ItemField.completedOn: '28.9.2026',
          ItemField.link: 'https://example.org/a/very/long/way/to/the/movie',
          ItemField.tags: 'another',
          ItemField.note: 'a note that is a little longer than the others',
          ItemField.details: 'some\nlines\nof\ntext\nand\neven\nmore',
        };
        final content = {
          ...entered.values,
          ...tags,
          tags.join(', '),
          // Suggested for the tag that has been typed.
          'another one',
          'another two',
        };

        Future<NewTitleForm> open(
          WidgetTester tester, {
          FakeLibrary? library,
          bool isFilled = true,
        }) async {
          await start(
            tester,
            window,
            () async =>
                library ??
                (FakeLibrary()
                  ..add(title, tags: [...tags, 'another one', 'another two'])),
          );
          await press(tester, LogicalKeyboardKey.keyN, control: true);
          final form = tester
              .widget<NewTitleWindow>(find.byType(NewTitleWindow))
              .form;
          if (isFilled) {
            form.type = MediaType.series;
            entered.forEach(form.setText);
            tags.forEach(form.addTag);
            form.setText(ItemField.tags, entered[ItemField.tags]!);
          }
          await tester.pumpAndSettle();
          return form;
        }

        final shown = find.descendant(
          of: find.byType(NewTitleWindow),
          matching: find.byType(EntryField),
        );

        for (final isFilled in [true, false]) {
          testWidgets(
            'has room for ${isFilled ? 'all' : 'empty'} fields of every status',
            (tester) async {
              final form = await open(tester, isFilled: isFilled);

              for (final status in MediaStatus.values) {
                if (!status.isAllowedFor(form.type)) continue;
                form.status = status;
                await tester.pumpAndSettle();
                expectOnlyPseudoLanguage(tester, content: content);
                expect(shown, findsNWidgets(6 + form.extraFields.length));
                for (final button in [
                  find.byType(PrimaryButton).last,
                  find.byType(SecondaryButton).first,
                ]) {
                  await tester.ensureVisible(button);
                  await tester.pumpAndSettle();
                  expect(button.hitTestable(), findsOneWidget);
                }
              }
            },
          );
        }

        testWidgets('has room for everything that can be wrong', (
          tester,
        ) async {
          final form = await open(tester);
          for (final (status, field, reasons) in [
            for (final field in [
              ItemField.title,
              ItemField.year,
              ItemField.link,
              ItemField.tags,
              ItemField.note,
              ItemField.details,
              ItemField.releaseDate,
            ])
              (MediaStatus.watchlist, field, InvalidReason.values),
            for (final field in [
              ItemField.season,
              ItemField.episode,
              ItemField.position,
              ItemField.rating,
            ])
              (MediaStatus.dropped, field, [InvalidReason.outOfRange]),
            (MediaStatus.watched, ItemField.completedOn, InvalidReason.values),
          ]) {
            form.status = status;
            for (final reason in reasons) {
              form.complain([(field: field, reason: reason)]);
              await tester.pumpAndSettle();
              expect(find.byType(ProblemText), findsOneWidget);
              expectOnlyPseudoLanguage(tester, content: content);
              // Moves into view without any help.
              expect(
                find.byType(ProblemText).hitTestable(),
                findsOneWidget,
                reason: '$field, $reason',
              );
            }
            form.textChanged(field);
          }
        });

        testWidgets('has room for suggestions and the menu', (tester) async {
          final form = await open(tester);
          form.focusOf(ItemField.tags).requestFocus();
          await tester.pumpAndSettle();
          expect(find.textContaining('another two'), findsOneWidget);
          expectOnlyPseudoLanguage(tester, content: content);

          form.focusOf(ItemField.title).requestFocus();
          // Scrolls to this field first.
          await tester.pumpAndSettle();
          final menu = find.byType(ChoiceButton<MediaStatus>);
          await tester.ensureVisible(menu);
          await tester.pumpAndSettle();
          await tester.tap(menu);
          await tester.pumpAndSettle();
          expect(Navigator.of(tester.element(menu)).canPop(), isTrue);
          expectOnlyPseudoLanguage(tester, content: content);
        });

        testWidgets('has room for the hints at the bottom', (tester) async {
          final library = FakeLibrary()
            ..saveError = const StorageException(StorageProblem.diskFull);
          await open(tester, library: library);

          final seen = <String>{};
          void expectHint() {
            final text = tester
                .widget<Text>(
                  find
                      .descendant(
                        of: find.byType(NoticeBar),
                        matching: find.byType(Text),
                      )
                      .first,
                )
                .data!;
            expect(seen.add(text), isTrue, reason: 'Still the same: $text');
            expectOnlyPseudoLanguage(tester, content: content);
            expect(
              find
                  .descendant(
                    of: find.byType(NoticeBar),
                    matching: find.byType(TextAction),
                  )
                  .hitTestable(),
              findsOneWidget,
            );
          }

          await press(tester, LogicalKeyboardKey.enter, control: true);
          expectHint();
          library.saveError = null;
          await press(tester, LogicalKeyboardKey.enter, control: true);
          expectHint();

          await tester.enterText(shown.first, title);
          await press(tester, LogicalKeyboardKey.escape);
          expectHint();

          library.saveError = const StorageException(StorageProblem.diskFull);
          await press(tester, LogicalKeyboardKey.keyZ, control: true);
          expectHint();
        });
      });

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
