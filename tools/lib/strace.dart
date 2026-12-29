/// Reads what `strace` recorded.
library;

import 'dart:convert';

import 'package:movietracker_tools/changes.dart';

/// Lets `strace` write one file per thread, called [log] and a number.
///
/// With `-D` the app stays the process that was started, so killing it works.
/// With `-y` file descriptors come with their path.
List<String> strace(String log) => [
  'strace',
  '-D',
  '-ff',
  '-y',
  '--seccomp-bpf',
  '-e',
  'trace=%file,%network,$_byDescriptor',
  '-o',
  log,
];

/// They change a file that is already open, even if only for reading.
const _byDescriptor =
    'ftruncate,fallocate,fchmod,fchown,fsetxattr,fremovexattr';

final _changing = RegExp(
  '^(?:${_byDescriptor.replaceAll(',', '|')}|creat|mkdir(?:at)?|rmdir|'
  'unlink(?:at)?|rename(?:at2?)?|(?:sym)?link(?:at)?|truncate|mknod(?:at)?|'
  'f?chmodat2?|chmod|l?chown|fchownat|utimes?|utimensat|futimesat|'
  'l?(?:set|remove)xattr)\$',
);

final _opening = RegExp(r'^open(?:at2?)?$');
final _openedForWriting = RegExp(
  r'\bO_(?:WRONLY|RDWR|CREAT|TRUNC|APPEND|TMPFILE)\b',
);

final _call = RegExp(r'^(\w+)\((.*)\) += (.*)$');

/// Devices such as the graphics card or `/dev/null` store nothing. In
/// `/dev/shm` there are files.
final _device = RegExp('^/dev/(?!shm/)');

final _internet = RegExp(r'\bAF_INET6?\b');

/// A path as text, or a file descriptor with its path.
final _path = RegExp(r'"((?:[^"\\]|\\.)*)"|(?:\d+|AT_FDCWD)<([^>]*)>');

/// Whether [line] is the last one of a thread.
bool isEnd(String line) => line.startsWith('+++ ');

/// The changes in one line of `strace`.
List<Change> readStrace(String line) {
  final call = _call.firstMatch(line);
  if (call == null) {
    // A call that never returned, because the process ended.
    return line.endsWith('<unfinished ...>')
        ? readStrace('${line.split('<unfinished').first}) = ?')
        : const [];
  }
  final [name, arguments, result] = call.groups([1, 2, 3]).cast<String>();

  if (_internet.hasMatch(arguments)) {
    return [Change(name, arguments, isNetwork: true)];
  }
  if (name == 'bind') {
    // Creates a file, unless the name is abstract and starts with an @.
    final socket = RegExp('sun_path="((?:[^"\\\\]|\\\\.)*)"');
    return [
      if (socket.firstMatch(arguments) case final path?)
        Change(name, _unescape(path[1]!)),
    ];
  }
  if (!_changing.hasMatch(name) &&
      !(_opening.hasMatch(name) && _openedForWriting.hasMatch(arguments))) {
    return const [];
  }

  final changes = <Change>[];
  var folder = '';
  for (final match in _path.allMatches(arguments)) {
    if (match[2] case final open?) {
      folder = _unescape(open);
      // Pipes, sockets and files that exist only in memory have no place.
      if (_byDescriptor.split(',').contains(name) &&
          folder.startsWith('/') &&
          !folder.startsWith('/memfd:')) {
        changes.add(Change(name, folder));
      }
      continue;
    }
    var path = _unescape(match[1]!);
    if (!path.startsWith('/') && folder.isNotEmpty) path = '$folder/$path';
    if (_device.hasMatch(path)) continue;
    changes.add(
      Change(name, path, alreadyThere: result.startsWith('-1 EEXIST')),
    );
  }
  return changes;
}

/// `strace` writes everything except ASCII as octal numbers.
String _unescape(String text) {
  if (!text.contains(r'\')) return text;
  const short = {'n': 10, 't': 9, 'r': 13, 'v': 11, 'f': 12};
  final bytes = <int>[];
  for (final match in RegExp(r'\\([0-7]{1,3}|.)|[^\\]').allMatches(text)) {
    final escaped = match[1];
    bytes.add(
      escaped == null
          ? match[0]!.codeUnitAt(0)
          : int.tryParse(escaped, radix: 8) ??
                short[escaped] ??
                escaped.codeUnitAt(0),
    );
  }
  return utf8.decode(bytes, allowMalformed: true);
}
