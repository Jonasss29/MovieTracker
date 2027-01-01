import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/desktop/clipboard.dart';
import 'package:movietracker/widgets/entry_field.dart';
import 'package:movietracker_core/movietracker_core.dart';

import 'fake_clipboard.dart';
import 'fake_library.dart';
import 'packed_font.dart';
import 'window_steps.dart';

const _link = 'https://stream.example/watch?v=1';
const _otherLink = 'https://cinema.example/2';

void main() {
  setUpAll(loadPackedFont);

  /// Keys and menus differ between a desktop and a phone, which is what Flutter
  /// takes for granted in tests.
  void testDesktop(
    String description,
    Future<void> Function(WidgetTester tester, FakeClipboard clipboard) test,
  ) => testWidgets(
    description,
    (tester) => test(tester, FakeClipboard(tester.binding)),
    variant: const TargetPlatformVariant({
      TargetPlatform.windows,
      TargetPlatform.linux,
    }),
  );

  Future<void> copy(WidgetTester tester) =>
      press(tester, LogicalKeyboardKey.keyC, control: true);
  Future<void> cut(WidgetTester tester) =>
      press(tester, LogicalKeyboardKey.keyX, control: true);
  Future<void> paste(WidgetTester tester) async {
    await press(tester, LogicalKeyboardKey.keyV, control: true);
    // As long as the app tries to read a blocked clipboard.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  group('the selected entry', () {
    testDesktop('gives its link away', (tester, clipboard) async {
      await startApp(
        tester,
        FakeLibrary()
          ..add('Night Ferry', link: _link)
          ..add('Salt Border', link: _otherLink),
      );
      await copy(tester);
      expect(clipboard.text, _link);
      expect(find.text(texts.linkCopied('Night Ferry')), findsOneWidget);

      await press(tester, LogicalKeyboardKey.arrowDown);
      await copy(tester);
      expect(clipboard.text, _otherLink);
      expect(find.text(texts.linkCopied('Salt Border')), findsOneWidget);
    });

    testDesktop('may have no link', (tester, clipboard) async {
      clipboard.text = 'something else';
      await startApp(tester, FakeLibrary(['Salt Border']));
      await copy(tester);
      expect(clipboard.text, 'something else');
      expect(find.text(texts.noLink), findsOneWidget);
    });

    testDesktop('says if its link was not copied, until it works', (
      tester,
      clipboard,
    ) async {
      clipboard.isBlocked = true;
      await startApp(tester, FakeLibrary()..add('Salt Border', link: _link));
      await copy(tester);
      expect(find.text(texts.linkNotCopied), findsOneWidget);
      expect(find.text(texts.linkCopied('Salt Border')), findsNothing);

      clipboard.isBlocked = false;
      await tap(tester, named(texts.retry));
      expect(clipboard.text, _link);
      expect(find.text(texts.linkCopied('Salt Border')), findsOneWidget);
    });

    testDesktop('takes another link, which can be undone', (
      tester,
      clipboard,
    ) async {
      final library = FakeLibrary()..add('Salt Border', link: _link);
      clipboard.text = ' $_otherLink\n';
      await startApp(tester, library);
      await paste(tester);
      expect(library.items.single.link, _otherLink);
      expect(
        find.text(texts.linkSaved('Salt Border', 'cinema.example')),
        findsOneWidget,
      );

      await tap(tester, named(texts.undo));
      expect(library.items.single.link, _link);
    });

    testDesktop('says if it has the link already', (tester, clipboard) async {
      clipboard.text = _link;
      await startApp(tester, FakeLibrary()..add('Salt Border', link: _link));
      await paste(tester);
      expect(find.text(texts.linkAlreadySaved('Salt Border')), findsOneWidget);
      expect(named(texts.undo), findsNothing);
    });

    for (final (name, text, problem) in [
      ('nothing', null, texts.noLinkInClipboard),
      ('a title', 'Night Ferry', texts.noLinkInClipboard),
      ('a program', 'file:///C:/film.exe', texts.noLinkInClipboard),
      ('a long link', '$_link${'x' * 4096}', texts.linkTooLong),
    ]) {
      testDesktop('keeps its link if there is $name in the clipboard', (
        tester,
        clipboard,
      ) async {
        final library = FakeLibrary()..add('Salt Border', link: _link);
        clipboard.text = text;
        await startApp(tester, library);
        await paste(tester);
        expect(library.items.single.link, _link);
        expect(find.text(problem), findsOneWidget);
      });
    }

    testDesktop('says if the clipboard cannot be read', (
      tester,
      clipboard,
    ) async {
      clipboard.isBlocked = true;
      await startApp(tester, FakeLibrary(['Salt Border']));
      await paste(tester);
      expect(find.text(texts.clipboardNotRead), findsOneWidget);
    });

    testDesktop('says why a link was not saved, until it works', (
      tester,
      clipboard,
    ) async {
      final library = FakeLibrary(['Salt Border'])
        ..saveError = const StorageException(StorageProblem.diskFull);
      clipboard.text = _link;
      await startApp(tester, library);
      await paste(tester);
      expect(find.text(texts.linkNotSaved(texts.diskFull)), findsOneWidget);

      // The app does not look into the clipboard again.
      clipboard.text = _otherLink;
      library.saveError = null;
      await tap(tester, named(texts.retry));
      expect(library.items.single.link, _link);
    });

    testDesktop('can have a long title and a long address', (
      tester,
      clipboard,
    ) async {
      clipboard.text = 'https://${'host' * 50}.example';
      await startApp(
        tester,
        FakeLibrary(['x' * 300]),
        size: narrowWindow,
        textScale: 2,
      );
      await paste(tester);
      final hint = find.textContaining('${'host' * 15}…');
      expect(tester.takeException(), isNull);
      expect(tester.getRect(hint).left, greaterThanOrEqualTo(0));
      expect(tester.getRect(hint).right, lessThanOrEqualTo(narrowWindow.width));
      expect(tester.getRect(hint).top, greaterThanOrEqualTo(0));
    });

    testDesktop('can be missing', (tester, clipboard) async {
      clipboard.text = _link;
      await startApp(tester, FakeLibrary());
      await copy(tester);
      await paste(tester);
      expect(clipboard.text, _link);
      expect(tester.takeException(), isNull);
    });
  });

  group('a field', () {
    Future<void> open(WidgetTester tester, String title) async {
      await startApp(tester, FakeLibrary()..add('Salt Border', link: _link));
      await press(tester, LogicalKeyboardKey.keyN, control: true);
      await tester.enterText(fieldNamed(texts.title), title);
      await tester.pumpAndSettle();
    }

    void mark(WidgetTester tester, int start, int end) =>
        tester
            .widget<TextField>(fieldNamed(texts.title))
            .controller!
            .selection = TextSelection(
          // Marked from right to left.
          baseOffset: end,
          extentOffset: start,
        );

    /// Opens the menu of the right mouse button and picks something.
    Future<void> pick(
      WidgetTester tester,
      String Function(MaterialLocalizations texts) label,
    ) async {
      final field = fieldNamed(texts.title);
      final context = tester.element(field);
      await tester.tapAt(
        tester.getTopLeft(field) + const Offset(20, 20),
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text(label(MaterialLocalizations.of(context))));
    }

    testDesktop('copies what is marked', (tester, clipboard) async {
      await open(tester, 'Night Ferry');
      mark(tester, 0, 5);
      await copy(tester);
      expect(clipboard.text, 'Night');
      expect(textIn(tester, texts.title), 'Night Ferry');
    });

    testDesktop('copies nothing if nothing is marked', (
      tester,
      clipboard,
    ) async {
      await open(tester, 'Night Ferry');
      await copy(tester);
      await cut(tester);
      // Not the link of the entry in the list either.
      expect(clipboard.text, isNull);
      expect(textIn(tester, texts.title), 'Night Ferry');
    });

    testDesktop('cuts, pastes and takes that back', (tester, clipboard) async {
      // Flutter takes back at once what was done in quick succession.
      Future<void> wait() => tester.pump(const Duration(seconds: 1));
      await open(tester, 'Night Ferry');
      await wait();
      mark(tester, 5, 11);
      await cut(tester);
      expect(clipboard.text, ' Ferry');
      expect(textIn(tester, texts.title), 'Night');

      await wait();
      await press(tester, LogicalKeyboardKey.home);
      await press(tester, LogicalKeyboardKey.keyV, control: true);
      expect(textIn(tester, texts.title), ' FerryNight');

      await wait();
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      expect(textIn(tester, texts.title), 'Night');
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      expect(textIn(tester, texts.title), 'Night Ferry');
    });

    testDesktop('has a menu that does the same', (tester, clipboard) async {
      await open(tester, 'Night');
      mark(tester, 0, 5);
      await pick(tester, (texts) => texts.copyButtonLabel);
      expect(clipboard.text, 'Night');
      expect(textIn(tester, texts.title), 'Night');
      expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);

      clipboard.text = null;
      mark(tester, 0, 5);
      await pick(tester, (texts) => texts.cutButtonLabel);
      expect(clipboard.text, 'Night');
      expect(textIn(tester, texts.title), '');

      await pick(tester, (texts) => texts.pasteButtonLabel);
      expect(textIn(tester, texts.title), 'Night');
    });

    testDesktop('keeps its text if that was not copied', (
      tester,
      clipboard,
    ) async {
      clipboard.isBlocked = true;
      await open(tester, 'Night Ferry');
      mark(tester, 0, 5);
      await cut(tester);
      expect(textIn(tester, texts.title), 'Night Ferry');
      expect(find.text(texts.textNotCopied), findsOneWidget);
    });
  });

  group('the button next to the link of a new title', () {
    Future<void> open(WidgetTester tester, {Size size = wideWindow}) async {
      await startApp(tester, FakeLibrary(['Salt Border']), size: size);
      await press(tester, LogicalKeyboardKey.keyN, control: true);
    }

    testDesktop('fills it in', (tester, clipboard) async {
      clipboard.text = '$_link ';
      for (final size in [wideWindow, narrowWindow]) {
        await tester.pumpWidget(const SizedBox());
        await open(tester, size: size);
        await tester.enterText(fieldNamed(texts.fieldLink), 'nonsense');
        await tap(tester, named(texts.paste));
        expect(textIn(tester, texts.fieldLink), _link);
        expect(find.byType(ProblemText), findsNothing);
        final field = tester.widget<TextField>(fieldNamed(texts.fieldLink));
        expect(field.focusNode!.hasFocus, isTrue);
      }
    });

    testDesktop('leaves it alone without a link', (tester, clipboard) async {
      clipboard.text = 'Night Ferry';
      await open(tester);
      await tester.enterText(fieldNamed(texts.fieldLink), 'https://');
      await tap(tester, named(texts.paste));
      expect(textIn(tester, texts.fieldLink), 'https://');
      expect(find.text(texts.noLinkInClipboard), findsOneWidget);
    });

    testWidgets('is a symbol if there is no room for its name', (tester) async {
      FakeClipboard(tester.binding).text = _link;
      await startApp(
        tester,
        FakeLibrary(['Salt Border']),
        size: narrowWindow,
        textScale: 2,
      );
      await press(tester, LogicalKeyboardKey.keyN, control: true);
      await tester.ensureVisible(named(texts.pasteLink));
      await tap(tester, named(texts.pasteLink));
      expect(textIn(tester, texts.fieldLink), _link);
    });
  });

  group('the guard', () {
    late FakeClipboard clipboard;
    late _Recorder system;
    late MethodChannel platform;

    setUp(() {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      clipboard = FakeClipboard(binding);
      system = _Recorder(binding.defaultBinaryMessenger);
      platform = MethodChannel(
        SystemChannels.platform.name,
        SystemChannels.platform.codec,
        ClipboardGuard(system),
      );
    });

    test('does not let Flutter look into the clipboard', () async {
      final answer = await platform.invokeMapMethod<String, Object?>(
        'Clipboard.hasStrings',
        Clipboard.kTextPlain,
      );
      expect(answer, {'value': true});
      expect(system.sent, isEmpty);
    });

    test('protects what Flutter copies', () async {
      await platform.invokeMethod<void>('Clipboard.setData', {'text': 'Salt'});
      expect(clipboard.text, 'Salt');
      expect(system.sent, isEmpty);

      clipboard.isBlocked = true;
      await expectLater(
        platform.invokeMethod<void>('Clipboard.setData', {'text': 'Border'}),
        throwsA(isA<PlatformException>()),
      );
    });

    test('passes everything else on', () async {
      clipboard.text = 'Salt';
      final answer = await platform.invokeMapMethod<String, Object?>(
        'Clipboard.getData',
        Clipboard.kTextPlain,
      );
      expect(answer, {'text': 'Salt'});
      await ClipboardGuard(system).send('another/channel', null);
      expect(system.sent, [platform.name, 'another/channel']);
    });
  });
}

/// Remembers which channels have been used.
class _Recorder implements BinaryMessenger {
  _Recorder(this._messenger);

  final BinaryMessenger _messenger;
  final sent = <String>[];

  @override
  Future<ByteData?>? send(String channel, ByteData? message) {
    sent.add(channel);
    return _messenger.send(channel, message);
  }

  @override
  void setMessageHandler(String channel, MessageHandler? handler) =>
      _messenger.setMessageHandler(channel, handler);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
