/// Checks for the hard rules in CLAUDE.md that no lint covers.
///
/// They search for patterns in the code and therefore miss some detours.
library;

/// Direct dependencies approved one by one. Only the owner extends this list.
const allowedPackages = <String, Set<String>>{
  'pubspec.yaml': {},
  'packages/core/pubspec.yaml': {
    'build_runner',
    'drift',
    'drift_dev',
    'flutter_lints',
    'sodium',
    'sqlite3',
    'test',
  },
  'app/pubspec.yaml': {
    'flutter',
    'flutter_lints',
    'flutter_localizations',
    'flutter_test',
    'intl',
    'movietracker_core',
  },
  'tools/pubspec.yaml': {'flutter_lints', 'test'},
};

/// Forbidden even as a dependency of a dependency, including their platform
/// packages such as `path_provider_linux`.
const forbiddenPackages = ['path_provider', 'shared_preferences'];

class Violation {
  const Violation(this.path, this.line, this.message);

  final String path;
  final int line;
  final String message;

  @override
  String toString() => '$path:$line: $message';
}

/// Checks [files], given as content by path. Paths are relative to the root of
/// the repository and use forward slashes.
List<Violation> checkFiles(Map<String, String> files) => [
  for (final MapEntry(key: path, value: content) in files.entries)
    if (path.endsWith('pubspec_overrides.yaml'))
      Violation(path, 1, 'overrides bypass the approved packages')
    else if (path.endsWith('pubspec.yaml'))
      ..._checkPubspec(path, content)
    else if (path.endsWith('pubspec.lock'))
      ..._checkLock(path, content)
    else if (path.endsWith('.dart'))
      ..._checkSource(path, content),
];

List<Violation> _checkPubspec(String path, String content) {
  final allowed = allowedPackages[path];
  if (allowed == null) {
    return [Violation(path, 1, 'unknown package, add it to allowedPackages')];
  }
  final violations = <Violation>[];
  var inDependencies = false;
  for (final (index, line) in content.split('\n').indexed) {
    final section = RegExp(r'^(\w+):\s*(.*)$').firstMatch(line);
    if (section != null) {
      final name = section[1]!;
      final inline = section[2]!.replaceFirst(RegExp('#.*'), '').trim();
      inDependencies = name == 'dependencies' || name == 'dev_dependencies';
      if (name == 'dependency_overrides') {
        violations.add(
          Violation(path, index + 1, 'overrides bypass the approved packages'),
        );
      } else if (inDependencies && inline.isNotEmpty) {
        violations.add(
          Violation(path, index + 1, 'write one package per line'),
        );
      }
      continue;
    }
    final package = RegExp(r'''^ +["']?(\w+)["']?\s*:''').firstMatch(line);
    if (!inDependencies || package == null) continue;
    // Deeper lines describe the package above, for example `sdk: flutter`.
    if (line.startsWith('   ')) continue;
    if (!allowed.contains(package[1])) {
      violations.add(
        Violation(path, index + 1, 'package ${package[1]} is not approved'),
      );
    }
  }
  return violations;
}

List<Violation> _checkLock(String path, String content) {
  final violations = <Violation>[];
  var package = '';
  for (final (index, line) in content.split('\n').indexed) {
    void report(String message) =>
        violations.add(Violation(path, index + 1, message));

    final name = RegExp(r'^  (\w+):\s*$').firstMatch(line);
    if (name != null) {
      package = name[1]!;
      if (forbiddenPackages.any(package.startsWith)) {
        report('package $package is forbidden, even indirectly');
      }
    }
    final source = RegExp(r'^    source: (\w+)').firstMatch(line);
    if (source != null && !{'hosted', 'sdk'}.contains(source[1])) {
      report('package $package comes from ${source[1]} instead of pub.dev');
    }
    final url = RegExp(r'^      url: "?([^"\s]+)').firstMatch(line);
    if (url != null && url[1] != 'https://pub.dev') {
      report('package $package does not come from pub.dev');
    }
  }
  return violations;
}

class _SourceRule {
  _SourceRule(
    this.message,
    String pattern, {
    required String scope,
    this.except,
    this.inComments = false,
  }) : pattern = RegExp(pattern, unicode: true),
       scope = RegExp(scope);

  final String message;
  final RegExp pattern;

  /// Paths the rule applies to.
  final RegExp scope;

  /// The one place where the pattern is allowed.
  final String? except;

  /// Searches comments instead of ignoring them.
  final bool inComments;
}

const _shipped = r'^(app|packages/\w+)/lib/';

final _sourceRules = [
  _SourceRule(
    'the core must not know Flutter',
    '''(?:import|export)\\s+['"](?:package:flutter|dart:ui)''',
    scope: '^packages/',
  ),
  _SourceRule(
    'nothing may be written to the console',
    r'\bdebugPrint\w*|\bdebugDump\w+|\bstdout\b|\bstderr\b|\bdart:developer\b',
    scope: _shipped,
  ),
  _SourceRule(
    'this lint guards a hard rule and must not be ignored',
    r'//\s*ignore(?:_for_file)?:.*\b(?:avoid_print|implementation_imports|'
        r'depend_on_referenced_packages|type=lint)\b',
    scope: '^(app|packages)/',
    inComments: true,
  ),
  _SourceRule(
    'texts belong into the ARB files',
    // A literal handed to a widget, or any literal with a German umlaut.
    r'(?:\b(?:Text|SelectableText)\s*\(|'
        r'\b(?:text|label|labelText|hintText|helperText|errorText|hint|'
        r'counterText|prefixText|suffixText|tooltip|message|title|'
        r'semanticLabel|semanticsLabel|barrierLabel)\s*:)\s*r?'
        r'''(?:'{3}|"{3}|['"])(?=[^'"\n]*\p{L})|'''
        r'''['"][^'"\n]*[äöüÄÖÜß]''',
    scope: '^app/lib/',
  ),
  _SourceRule(
    'colors belong into the design tokens',
    r'\bColor(?:\.from\w*)?\s*\(|\b(?:Cupertino)?Colors\.|\bHS[LV]Color\b',
    scope: '^app/lib/',
    except: 'app/lib/design/',
  ),
  _SourceRule(
    'the clipboard is only allowed in the protected copy function',
    r'\bClipboard(?:Data)?\b',
    scope: _shipped,
    except: 'app/lib/desktop/clipboard.dart',
  ),
  _SourceRule(
    'fields for text have to be an EntryField, which copies with protection',
    r'\b(?:Cupertino)?(?:Search)?Text(?:Form)?Field\b|\bEditableText\b|'
        r'\bSelect(?:ableText|ableRegion|ionArea)\b|'
        r'\bSearch(?:Bar|Anchor)\b|\bAutocomplete\b',
    scope: '^app/lib/',
    except: 'app/lib/widgets/entry_field.dart',
  ),
  // The single allowed place follows with the updates.
  _SourceRule(
    'the network is only allowed for updates',
    r'\bHttp(?:Client|Server)\b|\b(?:Raw|Secure|RawSecure|Server|Web)?Socket\b|'
        r'\b(?:RawServer|SecureServer|RawSecureServer|RawDatagram)Socket\b|'
        r'\bInternetAddress\b|\bNetworkInterface\b|\bImage\.network\b|'
        r'\bNetworkImage\b|\bNetworkAssetBundle\b|\bpackage:http/|'
        r'\bdate_symbol_data_(?:file|http_request)\b',
    scope: _shipped,
  ),
];

List<Violation> _checkSource(String path, String content) {
  final code = _blankComments(content);
  return [
    for (final rule in _sourceRules)
      if (rule.scope.hasMatch(path) &&
          !(rule.except != null && path.startsWith(rule.except!)))
        for (final match in rule.pattern.allMatches(
          rule.inComments ? content : code,
        ))
          Violation(
            path,
            '\n'.allMatches(content.substring(0, match.start)).length + 1,
            rule.message,
          ),
  ];
}

/// Replaces comments with spaces and keeps all positions. Strings are matched
/// too, so that `'https://…'` does not count as a comment.
String _blankComments(String source) => source.replaceAllMapped(
  RegExp(
    r"r'[^'\n]*'|"
    r'r"[^"\n]*"|'
    r"'''[\s\S]*?'''|"
    r'"""[\s\S]*?"""|'
    r"'(?:\\.|[^'\\\n])*'|"
    r'"(?:\\.|[^"\\\n])*"|'
    r'//[^\n]*|/\*[\s\S]*?\*/',
  ),
  (match) => match[0]!.startsWith('/')
      ? match[0]!.replaceAll(RegExp(r'[^\n]'), ' ')
      : match[0]!,
);
