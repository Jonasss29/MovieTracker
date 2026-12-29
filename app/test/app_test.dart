import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/app.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/l10n/generated/app_localizations_de.dart';
import 'package:movietracker_core/movietracker_core.dart';

void main() {
  final texts = AppLocalizationsDe();
  late DataFolder folder;

  setUp(() {
    final temp = Directory.systemTemp.createTempSync('movietracker-test-');
    folder = DataFolder.open(temp.path);
    addTearDown(() {
      folder.close();
      temp.deleteSync(recursive: true);
    });
  });

  testWidgets('shows the German text in the colors of the design', (
    tester,
  ) async {
    await tester.pumpWidget(
      MovieTrackerApp(openDataFolder: () => folder, quit: () {}),
    );

    final text = tester.widget<Text>(find.text(texts.underConstruction));
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));

    expect(text.style!.color, DesignTokens.blueHour.text);
    expect(scaffold.backgroundColor, DesignTokens.blueHour.skyTop);
  });

  testWidgets('falls back to German on systems in other languages', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(
      MovieTrackerApp(openDataFolder: () => folder, quit: () {}),
    );

    expect(find.text(texts.underConstruction), findsOneWidget);
  });

  group('without a usable data folder', () {
    const path = '/some/folder/data';

    Future<void> start(
      WidgetTester tester,
      DataFolderProblem problem, {
      VoidCallback? quit,
    }) => tester.pumpWidget(
      MovieTrackerApp(
        openDataFolder: () => throw DataFolderException(problem, path),
        quit: quit ?? () {},
      ),
    );

    testWidgets('names the folder that is not writable', (tester) async {
      await start(tester, DataFolderProblem.notWritable);

      expect(find.text(texts.dataFolderNotWritable), findsOneWidget);
      expect(find.text(path), findsOneWidget);
      expect(find.text(texts.underConstruction), findsNothing);
    });

    testWidgets('offers only to quit if the command line is wrong', (
      tester,
    ) async {
      await start(tester, DataFolderProblem.invalidPath);

      expect(find.text(texts.dataFolderInvalid), findsOneWidget);
      expect(find.text(texts.retry), findsNothing);
      expect(find.text(texts.quit), findsOneWidget);
    });

    testWidgets('starts as soon as the other app is closed', (tester) async {
      var inUse = true;
      await tester.pumpWidget(
        MovieTrackerApp(
          openDataFolder: () => inUse
              ? throw const DataFolderException(DataFolderProblem.inUse, path)
              : folder,
          quit: () {},
        ),
      );

      await tester.tap(find.text(texts.retry));
      await tester.pump();
      expect(find.text(texts.dataFolderInUse), findsOneWidget);

      inUse = false;
      await tester.tap(find.text(texts.retry));
      await tester.pump();
      expect(find.text(texts.underConstruction), findsOneWidget);
    });

    testWidgets('quits', (tester) async {
      var quits = 0;
      await start(tester, DataFolderProblem.inUse, quit: () => quits++);

      await tester.tap(find.text(texts.quit));

      expect(quits, 1);
    });

    testWidgets('fits the smallest window with 200 % text', (tester) async {
      tester.view
        ..physicalSize = const Size(400, 560)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await start(tester, DataFolderProblem.notWritable);
      await tester.ensureVisible(find.text(texts.quit));

      expect(tester.takeException(), isNull);
    });
  });
}
