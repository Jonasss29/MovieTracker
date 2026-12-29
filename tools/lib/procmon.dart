/// Reads what Process Monitor recorded, exported as CSV.
library;

import 'package:movietracker_tools/changes.dart';

/// The columns Process Monitor shows unless somebody changed them.
const _header =
    '"Time of Day","Process Name","PID","Operation","Path","Result","Detail"';

/// Everything up to the operation.
final _start = RegExp(r'"[^"]*","[^"]*","(\d+)","');

/// The detail comes last and may continue on the next line, which nobody needs.
final _row = RegExp(
  r'^"[^"]*","((?:[^"]|"")*)","(\d+)","([^"]*)",'
  r'"((?:[^"]|"")*)","([^"]*)","(.*)$',
);

final _access = RegExp('Desired Access: (.*?), Disposition: ([^,]+)');
final _writing = RegExp('Write|Append|Delete|All|Maximum');
final _drive = RegExp(r'^[A-Z]:$');
const _changingRegistry =
    'Reg(?:Set|Create|Delete|Rename|Load|Unload|Replace|Restore|Save)';
final _relevant = RegExp(
  '(?:CreateFile"|WriteFile"|Set|TCP |UDP |$_changingRegistry)',
);

/// Sorts the recorded changes by the processes the test has started.
class ProcmonReader {
  /// [starts] has a name for each start of interest, together with the program
  /// or a part of the command line it is recognized by. Processes that such a
  /// process starts belong to it.
  ProcmonReader(this.starts, {required this.program});

  final Map<String, String> starts;

  /// The file name of the app.
  final String program;

  late final changes = {for (final name in starts.keys) name: <Change>[]};

  /// Changes by other processes that mention the app, by process.
  final others = <String, List<Change>>{};

  /// Names from [starts] by process id.
  final _processes = <String, String>{};

  var _isFirst = true;
  late final _mention = RegExp(RegExp.escape(program), caseSensitive: false);

  void add(String line) {
    if (_isFirst) {
      _isFirst = false;
      if (line.replaceFirst('\uFEFF', '') != _header) {
        throw const FormatException(
          'Process Monitor has to show its original columns',
        );
      }
      return;
    }
    if (!_isInteresting(line)) return;
    final row = _row.firstMatch(line);
    if (row == null) {
      throw const FormatException('Process Monitor writes unknown lines');
    }
    final [process, id, action, quotedPath, result, detail] = row.groups([
      1, 2, 3, 4, 5, 6, //
    ]).cast<String>();
    final path = quotedPath.replaceAll('""', '"');

    if (action == 'Process Create') {
      final created = RegExp(r'^PID: (\d+)').firstMatch(detail)?[1];
      if (created == null) return;
      // The same drive may be called c: and C:.
      final command = '$path $detail'.toLowerCase();
      final name =
          _processes[id] ??
          starts.entries
              .where((start) => command.contains(start.value.toLowerCase()))
              .firstOrNull
              ?.key;
      // Windows gives the numbers of ended processes to new ones.
      if (name == null) {
        _processes.remove(created);
      } else {
        _processes[created] = name;
      }
      return;
    }

    final found = _changes(action, path, result, detail);
    if (_processes[id] case final name?) {
      changes[name]!.addAll(found);
    } else {
      final mentions = found.where((change) => _mention.hasMatch(change.path));
      if (mentions.isNotEmpty) (others[process] ??= []).addAll(mentions);
    }
  }

  /// Most of the over a million lines belong to other programs or change
  /// nothing. This is much faster than taking each of them apart.
  bool _isInteresting(String line) {
    final start = _start.matchAsPrefix(line);
    // The rest of a detail with several lines.
    if (start == null) return false;
    final action = start.end;
    if (line.startsWith('Process Create', action)) return true;
    if (_relevant.matchAsPrefix(line, action) == null) return false;
    return _processes.containsKey(start[1]) ||
        // Only the app is judged by what it opens.
        !line.startsWith('CreateFile', action) && line.contains(_mention);
  }
}

List<Change> _changes(
  String action,
  String path,
  String result,
  String detail,
) {
  if (action.startsWith('TCP ') || action.startsWith('UDP ')) {
    return [Change(action, path, isNetwork: true)];
  }
  // A connection between two programs, not a file.
  if (path.startsWith(r'\Device\NamedPipe')) return const [];
  if (action == 'CreateFile') {
    // Files that are mapped into memory change without any further event, so
    // opening them for writing has to count.
    final access = _access.firstMatch(detail);
    final onlyReads =
        access != null && !_writing.hasMatch(access[1]!) && access[2] == 'Open';
    return [
      if (!onlyReads)
        Change(action, path, alreadyThere: result == 'NAME COLLISION'),
    ];
  }
  if (action.startsWith('Reg')) {
    return [
      // Only affects the program itself, nothing is stored.
      if (!detail.contains('KeySetHandleTagsInformation')) Change(action, path),
    ];
  }
  if (action == 'WriteFile' || action.startsWith('Set')) {
    // Windows itself moves changed memory pages to the disk later, in the name
    // of any program. Whoever changed them had to open the file for writing.
    // Without the name of a file it is that as well: opening a whole drive
    // would have counted already.
    if (detail.contains('Paging I/O') || _drive.hasMatch(path)) return const [];
    return [
      Change(action, path),
      // The new name of a file, or a second one.
      if (RegExp(r'\bFileName: (.+?)"?$').firstMatch(detail) case final target?)
        Change(action, target[1]!),
    ];
  }
  return const [];
}
