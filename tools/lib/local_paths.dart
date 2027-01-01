/// Finds paths of the computer that built the app. Compilers may leave them in
/// debug information and stack traces, and they can contain the user name.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

final _localPath = RegExp(
  // A drive. Six more characters, because shorter matches happen by chance.
  r'[a-z]:(?:\\{1,2}|/(?!/))[ -~]{6,}|'
  // The usual folders on Linux and macOS, but not inside of a web address.
  r'(?<!https?://[^\s\x00]*)'
  '/(?:home|root|users|mnt|media|tmp|opt|github|__w)/[ -~]+',
  caseSensitive: false,
);

/// Texts in the engine: a folder on Google's build server and the made-up path
/// that browsers show for a chosen file. And two folders on the public build
/// server of the package `sqlite3`, which delivers SQLCipher ready to use. The
/// last one is in the signed Visual C++ runtime. Only Microsoft builds that
/// file, in a folder that changes with the version. Some bytes in the font
/// Figtree only look like a path.
final _harmless = RegExp(
  r'^(?:C:\\(?:b\\s\\w\\ir\\|fakep)|D:\\a\\sqlite3\.dart\\|'
  r'C:\\Users\\RUNNER~1\\AppData\\Local\\Temp\\compile-openssl|'
  r'[A-Z]:\\[^:]*\\vcruntime140\.amd64\.pdb$|'
  r'K:/A_e1`f;+$)',
);

final _utf16 = RegExp(r'(?:[ -~]\x00){6,}');

/// Searches [bytes] for texts in UTF-8 and UTF-16. [known] are folders that
/// must not appear, even if they do not look like a local path.
Set<String> findLocalPaths(
  Uint8List bytes, {
  Iterable<String> known = const [],
}) {
  if (bytes.length > 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
    bytes = Uint8List.fromList(gzip.decode(bytes));
  }
  final content = latin1.decode(bytes);
  final texts = [
    content,
    for (final match in _utf16.allMatches(content))
      match[0]!.replaceAll('\x00', ''),
  ];
  final patterns = [
    _localPath,
    for (final path in known)
      RegExp(
        path.split(RegExp(r'[\\/]+')).map(RegExp.escape).join(r'[\\/]+'),
        caseSensitive: false,
      ),
  ];
  return {
    for (final text in texts)
      for (final pattern in patterns)
        for (final match in pattern.allMatches(text))
          if (!_harmless.hasMatch(match[0]!)) match[0]!,
  };
}
