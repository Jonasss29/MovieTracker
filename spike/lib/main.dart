import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'report.dart';
import 'task_argon.dart';
import 'task_db.dart';
import 'task_db_perf.dart';
import 'task_keys.dart';
import 'task_native.dart';

/// Usage: movietracker_spike [--task=NAME] [--data=DIR] [--hold=SECONDS]
///
/// Opens a window, runs one task, writes `<data>/report-NAME.txt` and exits.
/// Without --task the window just stays open.
void main(List<String> args) {
  final options = Options.parse(args);
  runApp(SpikeApp(options: options));
}

class Options {
  Options({required this.task, required this.dataDir, required this.hold});

  factory Options.parse(List<String> args) {
    String? value(String name) => args
        .where((a) => a.startsWith('--$name='))
        .map((a) => a.substring(name.length + 3))
        .firstOrNull;
    final exeDir = File(Platform.resolvedExecutable).parent;
    return Options(
      task: value('task'),
      dataDir: Directory(value('data') ?? '${exeDir.parent.path}/data'),
      hold: Duration(seconds: int.parse(value('hold') ?? '0')),
    );
  }

  final String? task;
  final Directory dataDir;

  /// Keeps the process alive after the task so it can be inspected.
  final Duration hold;
}

class SpikeApp extends StatefulWidget {
  const SpikeApp({super.key, required this.options});

  final Options options;

  @override
  State<SpikeApp> createState() => _SpikeAppState();
}

class _SpikeAppState extends State<SpikeApp> {
  String _status = 'starting';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_run()));
  }

  Future<void> _run() async {
    final task = widget.options.task;
    if (task == null) {
      setState(() => _status = 'idle');
      return;
    }
    final dir = widget.options.dataDir..createSync(recursive: true);
    final report = Report(File('${dir.path}/report-$task.txt'));
    try {
      await switch (task) {
        'db' => runDbTask(dir, report),
        'argon' => runArgonTask(report),
        'argon-long' => runArgonLongTask(report),
        'keys' => runKeysTask(dir, report),
        'dbperf-off' => runDbPerfTask(dir, report, secure: false),
        'dbperf-on' => runDbPerfTask(dir, report, secure: true),
        'copy' || 'copy-secret' => runCopyTask(task, report),
        'clip-read' => runClipReadTask(report),
        'capture-on' || 'capture-off' => runCaptureTask(task, report),
        'window-save' || 'window-check' => runWindowTask(task, dir, report),
        'crash-av' ||
        'crash-abort' ||
        'crash-failfast' ||
        'crash-dart' => runCrashTask(task, report),
        'idle' => Future.value(),
        _ => throw ArgumentError('unknown task $task'),
      };
    } catch (e, s) {
      report.check('task finished without exception', false, '$e\n$s');
    }
    report.finish();
    setState(() => _status = report.passed ? 'PASSED' : 'FAILED');
    await Future<void>.delayed(widget.options.hold);
    exit(report.passed ? 0 : 1);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(),
    home: Scaffold(
      // Unusual colour, so the capture test can find it in a screenshot.
      backgroundColor: const Color(0xFFFF00FF),
      body: Center(child: Text('${widget.options.task}: $_status')),
    ),
  );
}
