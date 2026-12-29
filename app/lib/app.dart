import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';

class MovieTrackerApp extends StatelessWidget {
  const MovieTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: DesignTokens.blueHour.toTheme(),
      home: const _PlaceholderScreen(),
    );
  }
}

class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen();

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.skyTop,
      body: Center(
        child: Text(
          AppLocalizations.of(context).underConstruction,
          style: TextStyle(color: tokens.text),
        ),
      ),
    );
  }
}
