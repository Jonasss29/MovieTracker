/// Decides which changes the app may make outside of its own folder: none,
/// except for the known traces of the system.
library;

import 'dart:io';

/// Something a process did that can leave a trace. Failed attempts count too,
/// because they may succeed on another computer.
class Change {
  const Change(
    this.action,
    this.path, {
    this.isNetwork = false,
    this.alreadyThere = false,
  });

  /// The name `strace` or Process Monitor has for it.
  final String action;

  /// A file, a folder, a key of the registry or an address in the network.
  final String path;

  final bool isNetwork;

  /// Nothing happened, because the folder to be created exists.
  final bool alreadyThere;

  @override
  String toString() => '$action ${withoutUser(path)}';
}

/// Traces nobody can prevent (docs/SECURITY-CONCEPT.md §5.3), by place. Only
/// the owner extends this list.
final knownTraces = <String, String>{
  if (Platform.isWindows) ...{
    '${Platform.environment['LOCALAPPDATA']}\\AMD\\DxCache': 'graphics driver',
    r'HKCU\Software\AMD\HKIDs': 'graphics driver',
    // The driver bam.sys notes when each program ran. Process Monitor shows it
    // under the name of the program.
    r'HKLM\System\CurrentControlSet\Services\bam\State\UserSettings': 'Windows',
  },
};

class Verdict {
  final forbidden = <Change>[];

  /// How many changes there were, by their key in the list of known traces.
  final known = <String, int>{};

  /// Changes in the places where they belong.
  var allowed = 0;
}

/// Sorts [changes]. They may only happen in the folders [allowed] and at the
/// places [known].
Verdict judge(
  Iterable<Change> changes, {
  required Iterable<String> allowed,
  Iterable<String> known = const [],
}) {
  final verdict = Verdict();
  final allowedParts = [for (final path in allowed) _parts(path)];
  final knownParts = {for (final path in known) path: _parts(path)};
  for (final change in changes) {
    final parts = _parts(change.path);
    if (change.isNetwork) {
      verdict.forbidden.add(change);
    } else if (allowedParts.any((folder) => _startsWith(parts, folder))) {
      verdict.allowed++;
    } else if (knownParts.entries
            .where((entry) => _startsWith(parts, entry.value))
            .firstOrNull
        case final trace?) {
      verdict.known.update(trace.key, (count) => count + 1, ifAbsent: () => 1);
    } else if (change.alreadyThere &&
        allowedParts
            .followedBy(knownParts.values)
            .any((folder) => _startsWith(folder, parts))) {
      // Creating a folder with everything above it starts at the very top.
    } else {
      verdict.forbidden.add(change);
    }
  }
  return verdict;
}

/// Splits a path without looking at the disk. Windows and the registry ignore
/// upper and lower case.
List<String> _parts(String path) {
  final onLinux = path.startsWith('/');
  final parts = <String>[if (onLinux) '/'];
  for (final part
      in onLinux ? path.split('/') : path.toLowerCase().split(r'\')) {
    if (part == '..' && parts.length > 1) {
      parts.removeLast();
    } else if (part.isNotEmpty && part != '.') {
      parts.add(part);
    }
  }
  return parts;
}

bool _startsWith(List<String> parts, List<String> start) =>
    parts.length >= start.length &&
    start.indexed.every((part) => parts[part.$1] == part.$2);

/// Hides the name of the user, since results get copied into bug reports.
/// [home] is the folder of the user.
String withoutUser(String text, {String? home}) {
  home ??= Platform.environment[Platform.isWindows ? 'USERPROFILE' : 'HOME'];
  // Windows also writes paths without the letter of the drive.
  final folder = (home ?? '').replaceFirst(RegExp('^[A-Za-z]:'), '');
  if (folder.length > 1) {
    text = text.replaceAll(
      RegExp('(?:[A-Z]:)?${RegExp.escape(folder)}', caseSensitive: false),
      '~',
    );
  }
  return text.replaceAll(RegExp(r'S-1-5-21-[\d-]+'), '<user>');
}
