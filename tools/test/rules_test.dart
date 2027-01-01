import 'package:movietracker_tools/rules.dart';
import 'package:test/test.dart';

const _widget = 'app/lib/list/list_screen.dart';
const _core = 'packages/core/lib/src/commands.dart';

List<String> _check(String path, String content) => [
  for (final violation in checkFiles({path: content}))
    '${violation.line}: ${violation.message}',
];

void main() {
  group('packages', () {
    test('accepts the approved ones', () {
      expect(
        _check('app/pubspec.yaml', '''
name: movietracker
environment:
  sdk: ^3.13.7
dependencies:
  # Needed for dates
  flutter:
    sdk: flutter
  intl: 0.20.3
dev_dependencies:
  flutter_test:
    sdk: flutter
'''),
        isEmpty,
      );
    });

    test('reports others in both sections', () {
      expect(
        _check('app/pubspec.yaml', '''
dependencies:
  intl: 0.20.3
  http: 1.0.0
dev_dependencies:
  mocktail:
    git: https://example.com/mocktail
'''),
        [
          '3: package http is not approved',
          '5: package mocktail is not approved',
        ],
      );
    });

    test('keeps Flutter out of the core', () {
      expect(
        _check(
          'packages/core/pubspec.yaml',
          'dependencies:\n  flutter:\n    sdk: flutter\n',
        ),
        ['2: package flutter is not approved'],
      );
    });

    test('reports ways around the list', () {
      expect(_check('app/pubspec.yaml', 'dependencies: {http: any}\n'), [
        '1: write one package per line',
      ]);
      expect(
        _check('app/pubspec.yaml', 'dependency_overrides:\n  intl: any\n'),
        ['1: overrides bypass the approved packages'],
      );
      expect(_check('app/pubspec_overrides.yaml', ''), hasLength(1));
      expect(_check('packages/other/pubspec.yaml', ''), hasLength(1));
    });

    test('checks indirect packages and their origin', () {
      String entry(String name, String source, String url) =>
          '  $name:\n'
          '    dependency: transitive\n'
          '    description:\n'
          '      name: $name\n'
          '      url: "$url"\n'
          '    source: $source\n'
          '    version: "1.0.0"\n';

      expect(
        _check(
          'pubspec.lock',
          'packages:\n${entry('path', 'hosted', 'https://pub.dev')}',
        ),
        isEmpty,
      );
      expect(
        _check(
          'pubspec.lock',
          'packages:\n'
              '${entry('path_provider_linux', 'hosted', 'https://pub.dev')}'
              '${entry('shared_preferences', 'hosted', 'https://pub.dev')}'
              '${entry('intl', 'git', 'https://example.com/intl')}',
        ),
        [
          '2: package path_provider_linux is forbidden, even indirectly',
          '9: package shared_preferences is forbidden, even indirectly',
          '20: package intl does not come from pub.dev',
          '21: package intl comes from git instead of pub.dev',
        ],
      );
    });
  });

  group('code', () {
    void reports(String path, String message, List<String> samples) {
      for (final sample in samples) {
        expect(_check(path, '\n$sample\n'), ['2: $message'], reason: sample);
      }
    }

    void accepts(String path, List<String> samples) {
      for (final sample in samples) {
        expect(_check(path, sample), isEmpty, reason: sample);
      }
    }

    test('core does not import Flutter', () {
      reports(_core, 'the core must not know Flutter', [
        "import 'package:flutter/foundation.dart';",
        "import 'package:flutter_test/flutter_test.dart';",
        "export 'dart:ui';",
      ]);
      accepts(_widget, ["import 'package:flutter/widgets.dart';"]);
    });

    test('nothing goes to the console', () {
      reports(_core, 'nothing may be written to the console', [
        'stdout.writeln(title);',
        "import 'dart:developer';",
      ]);
      reports(_widget, 'nothing may be written to the console', [
        'debugPrint(title);',
        'debugPrintStack();',
      ]);
    });

    test('important lints stay on', () {
      const message = 'this lint guards a hard rule and must not be ignored';
      reports(_widget, message, [
        '// ignore: avoid_print',
        '// ignore_for_file: prefer_final_locals, implementation_imports',
        'foo(); // ignore: depend_on_referenced_packages',
        '// ignore_for_file: type=lint',
      ]);
      accepts(_widget, ['// ignore: prefer_final_locals']);
    });

    test('texts come from the ARB files', () {
      reports(_widget, 'texts belong into the ARB files', [
        "Text('Titel')",
        "Text(\n  'Titel',\n)",
        "Text('''Titel''')",
        r"Text('$count Folgen')",
        "IconButton(tooltip: 'Neu')",
        "TextSpan(text: 'Neu')",
        "final empty = 'Nichts für heute';",
      ]);
      accepts(_widget, [
        'Text(texts.title)',
        "Text('')",
        "Text(' · ')",
        "final key = 'list.position';",
        "// Text('Titel')",
      ]);
    });

    test('colors come from the design tokens', () {
      reports(_widget, 'colors belong into the design tokens', [
        'const Color(0xFF000000)',
        'Color.fromARGB(1, 2, 3, 4)',
        'Colors.white',
        'HSLColor.fromAHSL(1, 2, 3, 4)',
      ]);
      accepts(_widget, ['tokens.text', 'Color? color;', 'Color.lerp(a, b, t)']);
      accepts('app/lib/design/design_tokens.dart', ['Color(0xFF000000)']);
    });

    test('clipboard is protected', () {
      reports(
        _widget,
        'the clipboard is only allowed in the protected copy function',
        ["Clipboard.getData('text/plain');", 'final ClipboardData data;'],
      );
      accepts('app/lib/desktop/clipboard.dart', [
        "Clipboard.getData('text/plain');",
      ]);
      reports(
        _widget,
        'fields for text have to be an EntryField, which copies with '
        'protection',
        [
          'TextField(controller: title)',
          'const TextFormField();',
          'CupertinoSearchTextField()',
          'SelectionArea(child: child)',
          'SelectableText(path)',
        ],
      );
      accepts(_widget, [
        'TextFieldTapRegion(child: child)',
        'findAncestorStateOfType<EditableTextState>()',
      ]);
    });

    test('there is no network access', () {
      const message = 'the network is only allowed for updates';
      reports(_core, message, [
        'HttpClient();',
        'Socket.connect(host, 80);',
        'RawDatagramSocket.bind(host, 0);',
        "import 'package:intl/date_symbol_data_http_request.dart';",
      ]);
      reports(_widget, message, ['Image.network(url)', 'NetworkImage(url)']);
    });

    test('comments are ignored, links in strings are not comments', () {
      accepts(_widget, [
        '// Never call Clipboard.setData here.',
        '/* Colors.white\n   HttpClient */',
      ]);
      expect(_check(_widget, "f('https://example.com', Colors.white);"), [
        '1: colors belong into the design tokens',
      ]);
    });
  });
}
