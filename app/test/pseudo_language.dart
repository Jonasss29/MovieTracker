import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';

/// Strange and longer versions of all texts, for example `[Fîlm~~]`. They
/// reveal texts that do not come from the ARB files and layouts that are too
/// tight for other languages (PLAN.md §3.5).
class PseudoLanguage extends LocalizationsDelegate<AppLocalizations> {
  const PseudoLanguage();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) async => _PseudoTexts();

  @override
  bool shouldReload(PseudoLanguage old) => false;
}

/// Reads the texts from the ARB file, so that new ones need no work here.
class _PseudoTexts implements AppLocalizations {
  static final _source = jsonDecode(
    File('lib/l10n/app_de.arb').readAsStringSync(),
  ) as Map<String, dynamic>;

  static final _names = {
    for (final name in _source.keys)
      if (!name.startsWith('@')) Symbol(name): name,
  };

  @override
  String get localeName => 'de';

  @override
  Object? noSuchMethod(Invocation invocation) {
    final name = _names[invocation.memberName];
    if (name == null) return super.noSuchMethod(invocation);
    var text = _source[name] as String;
    if (RegExp(r'\{\w+,').hasMatch(text)) {
      throw UnimplementedError('$name has forms for numbers or choices');
    }
    // The methods take their arguments in the order of this description.
    final description = _source['@$name'] as Map<String, dynamic>;
    final placeholders =
        (description['placeholders'] as Map<String, dynamic>? ?? const {}).keys;
    text = _disguise(text);
    for (final (index, placeholder) in placeholders.indexed) {
      text = text.replaceAll(
        '{$placeholder}',
        '${invocation.positionalArguments[index]}',
      );
    }
    return text;
  }

  /// 40 % longer, which is what translations need at most, except for very
  /// short ones.
  static String _disguise(String text) {
    const letters = {
      'a': 'å', 'e': 'é', 'i': 'î', 'o': 'ø', 'u': 'ü', //
      'A': 'Å', 'E': 'É', 'I': 'Î', 'O': 'Ø', 'U': 'Û',
    };
    final changed = text.splitMapJoin(
      RegExp(r'\{\w+\}'),
      onNonMatch: (part) =>
          part.split('').map((letter) => letters[letter] ?? letter).join(),
    );
    return '[$changed${'~' * (text.length * 0.4).ceil()}]';
  }
}

/// Fails if the window shows a text that is neither disguised nor [content],
/// which is what the user has entered or what comes from the system. Numbers
/// without letters need no translation. Several values in one line count one by
/// one.
void expectOnlyPseudoLanguage(
  WidgetTester tester, {
  Set<String> content = const {},
}) {
  final texts = {
    for (final widget in tester.widgetList<RichText>(find.byType(RichText)))
      // Finds the symbols of Flutter as well, whose font is not packed.
      ...widget.text.toPlainText().split(valueSeparator),
    for (final widget in tester.widgetList<EditableText>(
      find.byType(EditableText),
    ))
      if (widget.controller.text.isNotEmpty) widget.controller.text,
    for (final widget in tester.widgetList<Tooltip>(find.byType(Tooltip)))
      ?widget.message,
  };
  expect(texts, isNotEmpty);
  expect(
    texts
        .difference(content)
        .where((text) => _letter.hasMatch(text) && !_disguised.hasMatch(text)),
    isEmpty,
    reason: 'These texts do not come from the ARB files',
  );
}

final _letter = RegExp(r'\p{L}', unicode: true);

final _disguised = RegExp(r'^\[.*~\]$', dotAll: true);
