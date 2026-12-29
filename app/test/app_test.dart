import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/app.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/l10n/generated/app_localizations_de.dart';

void main() {
  testWidgets('shows the German text in the colors of the design', (
    tester,
  ) async {
    await tester.pumpWidget(const MovieTrackerApp());

    final text = tester.widget<Text>(
      find.text(AppLocalizationsDe().underConstruction),
    );
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));

    expect(text.style!.color, DesignTokens.blueHour.text);
    expect(scaffold.backgroundColor, DesignTokens.blueHour.skyTop);
  });

  testWidgets('falls back to German on systems in other languages', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const MovieTrackerApp());

    expect(find.text(AppLocalizationsDe().underConstruction), findsOneWidget);
  });
}
