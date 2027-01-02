import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/app.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/l10n/generated/app_localizations_de.dart';
import 'package:movietracker/widgets/entry_field.dart';
import 'package:movietracker_core/movietracker_core.dart';

import 'fake_window.dart';

/// The texts that the app shows in tests.
final texts = AppLocalizationsDe();

const wideWindow = Size(1280, 800);
const mediumWindow = Size(700, 700);
const narrowWindow = Size(420, 700);

/// Starts the app and waits until it has shown [library].
Future<void> startApp(
  WidgetTester tester,
  MediaLibrary library, {
  Size size = wideWindow,
  double textScale = 1,
  LocalizationsDelegate<AppLocalizations> texts = AppLocalizations.delegate,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MovieTrackerApp(
      openLibrary: () async => library,
      window: FakeWindow(),
      quit: () {},
      texts: texts,
    ),
  );
  await tester.pumpAndSettle();
}

/// Something to press, by what a screen reader says.
Finder named(Pattern label) => find.bySemanticsLabel(label);

Finder tabNamed(String label, int count) =>
    named(texts.tabWithCount(label, '$count'));

/// The field for text with this name.
Finder fieldNamed(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is EntryField && widget.label == label,
  ),
  matching: find.byType(TextField),
);

String textIn(WidgetTester tester, String label) =>
    tester.widget<TextField>(fieldNamed(label)).controller!.text;

bool isSelected(WidgetTester tester, Finder finder) =>
    tester.getSemantics(finder).flagsCollection.isSelected.toBoolOrNull() ??
    false;

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool control = false,
}) async {
  if (control) await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
  await tester.sendKeyEvent(key);
  if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
  await tester.pumpAndSettle();
}

/// What a screen reader says about the widget with the focus.
String focusedName(WidgetTester tester) => tester
    .getSemantics(
      find.byElementPredicate(
        (element) => element == FocusManager.instance.primaryFocus!.context,
      ),
    )
    .label;

/// Presses the Tab key until the widget with this [name] has the focus.
Future<void> tabTo(WidgetTester tester, String name) async {
  for (var i = 0; i < 60; i++) {
    await press(tester, LogicalKeyboardKey.tab);
    if (focusedName(tester) == name) return;
  }
  fail('The Tab key does not lead to "$name"');
}
