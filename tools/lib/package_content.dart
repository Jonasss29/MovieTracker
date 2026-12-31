/// Checks the files of the packaged app before they are packed.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:movietracker_tools/local_paths.dart';

/// Describes everything in the folder [app] that must not be handed on.
/// [known] are folders of this computer, see [findLocalPaths].
List<String> checkContent(Directory app, {Iterable<String> known = const []}) {
  final files = {
    for (final file
        in app.listSync(recursive: true, followLinks: false).whereType<File>())
      file.path.substring(app.path.length): file.readAsBytesSync(),
  };
  final names = {
    for (final path in files.keys)
      path.split(RegExp(r'[\\/]')).last.toLowerCase(),
  };
  return [
    for (final MapEntry(key: path, value: bytes) in files.entries) ...[
      for (final found in findLocalPaths(bytes, known: known))
        '$path contains a local path: $found',
      // Windows does not bring the Visual C++ runtime along.
      if (path.endsWith('.exe') || path.endsWith('.dll'))
        for (final library in {
          for (final match in _visualCppRuntime.allMatches(
            latin1.decode(bytes),
          ))
            match[0]!.toLowerCase(),
        }.difference(names))
          '$path needs $library, which is not in the package',
    ],
  ];
}

/// Shortens the path of the debug file in a library for Windows to its name.
/// It names a folder of this computer, and nobody gets the debug file anyway.
/// Returns null if there is none.
///
/// Only for files without a signature, which would not be valid anymore.
Uint8List? withoutDebugPath(Uint8List library) {
  // "RSDS", an id with 20 bytes, then the path up to a zero.
  final match = RegExp(
    r'RSDS[\x00-\xff]{20}([ -\xff]*[\\/])([ -\xff]+\.pdb)\x00',
  ).firstMatch(latin1.decode(library));
  if (match == null) return null;
  final name = latin1.encode(match[2]!);
  final start = match.end - 1 - match[1]!.length - name.length;
  return Uint8List.fromList(library)
    ..fillRange(start, match.end, 0)
    ..setAll(start, name);
}

final _visualCppRuntime = RegExp(
  r'\b(?:vcruntime|msvcp|concrt|vccorlib)\d+\w*\.dll\b',
  caseSensitive: false,
);
