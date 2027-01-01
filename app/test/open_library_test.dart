import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/start/open_library.dart';
import 'package:movietracker_core/movietracker_core.dart';

import 'test_folder.dart';

/// With real files, unlike the tests of the window.
void main() {
  late String path;

  File database() => File('$path${Platform.pathSeparator}movietracker.db');

  setUp(() => path = testFolder('open-library').path);

  /// Creates data like an app that has been closed since.
  Future<void> prepare(Future<void> Function(MediaLibrary library) use) async {
    final folder = DataFolder.open(path);
    await MediaLibrary.create(folder);
    final library = await MediaLibrary.open(folder, appVersion: '0.0.0');
    await use(library);
    await library.close();
    folder.close();
  }

  /// Expects that the folder is free again after [problem].
  Future<void> expectRefused(Matcher problem) async {
    await expectLater(openLibrary(path), throwsA(problem));
    DataFolder.open(path).close();
  }

  test('refuses encrypted data', () async {
    await prepare(
      (library) =>
          library.encrypt(Protection(Password('p'), RecoveryKey.generate())),
    );

    await expectRefused(isA<WrongSecretException>());
  });

  test('refuses damaged data and leaves them alone', () async {
    await prepare((_) async {});
    final damaged = database().readAsBytesSync()..fillRange(16, 2000, 7);
    database().writeAsBytesSync(damaged);

    await expectRefused(
      isA<StorageException>().having(
        (error) => error.problem,
        'problem',
        StorageProblem.damaged,
      ),
    );
    expect(database().readAsBytesSync(), damaged);
  });

  // The last one, because it does not release the folder.
  test('creates the data at the first start', () async {
    final library = await openLibrary(path);

    expect(await library.watchItems().first, isEmpty);
    expect(database().existsSync(), isTrue);
    await library.close();
  });
}
