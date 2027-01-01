import 'dart:convert';
import 'dart:io';

import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

void main() {
  late Directory temp;
  late String data;

  String inData(String name) =>
      [data, ...name.split('/')].join(Platform.pathSeparator);

  Matcher throwsProblem(DataFolderProblem problem) => throwsA(
    isA<DataFolderException>()
        .having((error) => error.problem, 'problem', problem)
        .having((error) => error.path, 'path', data),
  );

  setUp(() {
    temp = Directory.systemTemp.createTempSync('movietracker-test-');
    data = '${temp.path}${Platform.pathSeparator}data';
  });
  tearDown(() => temp.deleteSync(recursive: true));

  test('creates the folder and leaves only the lock and runtime', () {
    DataFolder.open(data).close();

    expect(
      Directory(data).listSync().map((entry) => entry.path),
      unorderedEquals([inData('.lock'), inData('runtime')]),
    );
  });

  test('works with spaces, umlauts and other special characters', () {
    data = "${temp.path}${Platform.pathSeparator}Für Größe & 100 % 'ß' 映画 🎬";

    DataFolder.open(data).close();

    expect(File(inData('.lock')).existsSync(), isTrue);
  });

  test('clears what earlier starts left in runtime, but not its own', () {
    for (final name in ['runtime/1/sub/file', 'runtime/$pid/file', 'keep']) {
      File(inData(name)).createSync(recursive: true);
    }

    DataFolder.open(data).close();

    expect(Directory(inData('runtime')).listSync().map((entry) => entry.path), [
      inData('runtime/$pid'),
    ]);
    expect(File(inData('runtime/$pid/file')).existsSync(), isTrue);
    expect(File(inData('keep')).existsSync(), isTrue);
  });

  test(
    'is refused while another process uses it, but not after a crash',
    () async {
      final other = await Process.start(Platform.resolvedExecutable, [
        'test/hold_data_folder.dart',
        data,
      ]);
      addTearDown(other.kill);
      // On Windows dart.exe only starts another process, which holds the lock
      // and would outlive it for a moment.
      final holder = int.parse(await utf8.decodeStream(other.stdout.take(1)));
      final foreign = File(inData('runtime/1/file'))
        ..createSync(recursive: true);

      expect(
        () => DataFolder.open(data),
        throwsProblem(DataFolderProblem.inUse),
      );
      expect(foreign.existsSync(), isTrue);
      expect(DataFolder.isInUse(data), isTrue);

      Process.killPid(holder, ProcessSignal.sigkill);
      await other.exitCode;
      expect(DataFolder.isInUse(data), isFalse);
      DataFolder.open(data).close();
    },
  );

  test('reports a folder that cannot be created', () {
    File(data).createSync();

    expect(
      () => DataFolder.open(data),
      throwsProblem(DataFolderProblem.notWritable),
    );
  });

  test('reports a folder in which no file can be created', () {
    Directory(inData('.write-test')).createSync(recursive: true);

    expect(
      () => DataFolder.open(data),
      throwsProblem(DataFolderProblem.notWritable),
    );
  });

  test('looking for another app changes nothing', () {
    expect(DataFolder.isInUse(''), isFalse);
    expect(DataFolder.isInUse(data), isFalse);
    expect(Directory(data).existsSync(), isFalse);
  });

  test('knows whether there is any data', () {
    expect(DataFolder.holdsData(data), isFalse);

    DataFolder.open(data).close();
    expect(DataFolder.holdsData(data), isFalse);

    File(inData('movietracker.db')).createSync();
    expect(DataFolder.holdsData(data), isTrue);
  });

  test('reports an invalid path', () {
    data = '';

    expect(
      () => DataFolder.open(data),
      throwsProblem(DataFolderProblem.invalidPath),
    );
  });
}
