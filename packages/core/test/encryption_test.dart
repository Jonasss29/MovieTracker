import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:movietracker_core/movietracker_core.dart';
import 'package:movietracker_core/src/database/backup.dart';
import 'package:movietracker_core/src/database/data_files.dart';
import 'package:movietracker_core/src/paths.dart';
import 'package:test/test.dart';

import 'library_fixture.dart';

void main() {
  const title = 'Canary Title';
  const note = 'canary-note';
  const link = 'https://canary.example/watch';

  final password = Password('first');
  final recoveryKey = RecoveryKey.generate();
  final protection = Protection(password, recoveryKey, cost: cheap);
  final newPassword = Password('second');
  final newProtection = Protection(
    newPassword,
    RecoveryKey.generate(),
    cost: cheap,
  );
  final isWrong = throwsA(isA<WrongSecretException>());

  Matcher throwsProblem(StorageProblem problem) => throwsA(
    isA<StorageException>().having((e) => e.problem, 'problem', problem),
  );

  Future<MediaItem> addCanary(LibraryFixture fixture) => fixture.add(
    title: title,
    status: MediaStatus.watched,
    note: note,
    link: link,
    completedOn: fixture.today,
  );

  Iterable<File> allFiles(LibraryFixture fixture) =>
      Directory(fixture.path('.'))
          .listSync(recursive: true)
          .whereType<File>()
          // Windows does not let anyone read the locked file.
          .where((file) => nameOf(file.path) != '.lock');

  /// The files that contain anything the user has entered.
  List<String> readableFiles(LibraryFixture fixture) => [
    for (final file in allFiles(fixture))
      if (const [
        'Canary',
        'canary',
        'SQLite format',
      ].any(latin1.decode(file.readAsBytesSync()).contains))
        nameOf(file.path),
  ];

  List<String> backups(LibraryFixture fixture) {
    final folder = Directory(fixture.path('backups'));
    return [
      if (folder.existsSync())
        for (final entry in folder.listSync()) nameOf(entry.path),
    ]..sort();
  }

  /// Opens a backup as if its files were the only ones.
  Future<String?> titleInBackup(
    LibraryFixture fixture,
    String name,
    String id, {
    Secret? secret,
  }) async {
    final temp = Directory.systemTemp.createTempSync('movietracker-test-');
    final source = DataFiles(join(join(fixture.path('backups'), name), '.'));
    final target = DataFiles(temp.path);
    source.database.copySync(target.database.path);
    source.bootstrap.copySync(target.bootstrap.path);
    final folder = DataFolder.open(temp.path);
    MediaLibrary? library;
    try {
      library = await MediaLibrary.open(
        folder,
        appVersion: '0.1.0',
        secret: secret,
      );
      return (await library.item(id))?.title;
    } finally {
      await library?.close();
      folder.close();
      temp.deleteSync(recursive: true);
    }
  }

  test('data created with a password are never readable', () async {
    final fixture = await LibraryFixture.create(protection: protection);
    final item = await addCanary(fixture);

    expect(readableFiles(fixture), isEmpty);
    expect(await MediaLibrary.stateOf(fixture.folder), LibraryState.locked);
    await fixture.reopen(recoveryKey);
    expect(await fixture.item(item.id), item);
    expect(readableFiles(fixture), isEmpty);
    expect(backups(fixture), isEmpty);
  });

  test('the search for readable data finds them without a password', () async {
    final fixture = await LibraryFixture.create();
    await addCanary(fixture);

    expect(readableFiles(fixture), [databaseName]);
  });

  test('a wrong secret does not open the data and changes nothing', () async {
    final fixture = await LibraryFixture.create(protection: protection);
    final item = await addCanary(fixture);
    await fixture.library.close();
    Map<String, Uint8List> content() => {
      for (final file in allFiles(fixture)) file.path: file.readAsBytesSync(),
    };
    final before = content();

    for (final secret in [newPassword, RecoveryKey.generate(), null]) {
      await expectLater(
        MediaLibrary.open(fixture.folder, appVersion: '0.1.0', secret: secret),
        isWrong,
      );
    }

    expect(content(), before);
    await fixture.reopen(password);
    expect(await fixture.item(item.id), item);
  });

  test('encryption can be switched on, off and on again', () async {
    final fixture = await LibraryFixture.create();
    final library = fixture.library;
    final item = await addCanary(fixture);

    await library.encrypt(protection);
    expect(readableFiles(fixture), isEmpty);
    expect(backups(fixture), isEmpty);
    expect(await fixture.item(item.id), item);
    await fixture.reopen(password);
    expect(await fixture.item(item.id), item);
    expect(await fixture.viewingDays(item.id), [fixture.today]);

    fixture.wait(const Duration(seconds: 1));
    await fixture.library.decrypt(current: password);
    expect(readableFiles(fixture), [databaseName]);
    expect(backups(fixture), hasLength(1));
    expect(
      await titleInBackup(
        fixture,
        backups(fixture).single,
        item.id,
        secret: password,
      ),
      title,
    );
    await fixture.reopen();
    expect(await fixture.item(item.id), item);

    fixture.wait(const Duration(seconds: 1));
    await fixture.library.encrypt(newProtection);
    expect(readableFiles(fixture), isEmpty);
    // The encrypted backup stays, only readable ones have to go.
    expect(backups(fixture), hasLength(1));
    await fixture.reopen(newPassword);
    expect(await fixture.item(item.id), item);
  });

  test('changing the password also changes it for the backups', () async {
    final fixture = await LibraryFixture.create(protection: protection);
    final item = await addCanary(fixture);
    createBackup(fixture.path('.'), fixture.now);
    final before = File(fixture.path(databaseName)).readAsBytesSync();

    await fixture.library.changePassword(
      newPassword,
      current: password,
      cost: cheap,
    );

    expect(File(fixture.path(databaseName)).readAsBytesSync(), before);
    // It is still open.
    expect(await fixture.item(item.id), item);
    final backup = backups(fixture).single;
    await expectLater(
      titleInBackup(fixture, backup, item.id, secret: password),
      isWrong,
    );
    for (final secret in [newPassword, recoveryKey]) {
      expect(
        await titleInBackup(fixture, backup, item.id, secret: secret),
        title,
      );
    }
    await fixture.library.close();
    await expectLater(fixture.reopen(password), isWrong);
    await fixture.reopen(newPassword);
    expect(await fixture.item(item.id), item);
  });

  test('a forgotten password is replaced with the recovery key', () async {
    final fixture = await LibraryFixture.create(protection: protection);
    final item = await addCanary(fixture);
    await fixture.reopen(recoveryKey);

    await fixture.library.changePassword(
      newPassword,
      current: recoveryKey,
      cost: cheap,
    );

    for (final secret in [newPassword, recoveryKey]) {
      await fixture.reopen(secret);
      expect(await fixture.item(item.id), item);
    }
  });

  test('a new recovery key replaces the old one', () async {
    final fixture = await LibraryFixture.create(protection: protection);
    final next = RecoveryKey.generate();

    await fixture.library.changeRecoveryKey(next, current: password);

    await fixture.reopen(password);
    await fixture.reopen(next);
    await fixture.library.close();
    await expectLater(fixture.reopen(recoveryKey), isWrong);
    await fixture.reopen(next);
  });

  for (final deleteBackups in [true, false]) {
    test(
      'encrypting again ${deleteBackups ? 'deletes' : 'keeps'} old backups',
      () async {
        final fixture = await LibraryFixture.create(protection: protection);
        final item = await addCanary(fixture);
        createBackup(fixture.path('.'), fixture.now);
        final oldBootstrap = File(fixture.path(bootstrapName))
            .readAsBytesSync();

        await fixture.library.encryptAgain(
          newProtection,
          current: password,
          deleteBackups: deleteBackups,
        );

        expect(await fixture.item(item.id), item);
        expect(readableFiles(fixture), isEmpty);
        expect(backups(fixture), hasLength(deleteBackups ? 0 : 1));
        if (!deleteBackups) {
          expect(
            await titleInBackup(
              fixture,
              backups(fixture).single,
              item.id,
              secret: password,
            ),
            title,
          );
        }
        await fixture.library.close();
        for (final secret in [password, recoveryKey]) {
          await expectLater(fixture.reopen(secret), isWrong);
        }
        // An old copy is of no use for the new data.
        final current = File(fixture.path(bootstrapName)).readAsBytesSync();
        File(fixture.path(bootstrapName)).writeAsBytesSync(oldBootstrap);
        await expectLater(
          fixture.reopen(password),
          throwsProblem(StorageProblem.keysMissing),
        );
        File(fixture.path(bootstrapName)).writeAsBytesSync(current);
        await fixture.reopen(newPassword);
        expect(await fixture.item(item.id), item);
      },
    );
  }

  test('changes can still be undone afterwards', () async {
    final fixture = await LibraryFixture.create();
    final item = await addCanary(fixture);
    await fixture.library.updateItem(item.id, const ItemEdit(title: 'Other'));

    await fixture.library.encrypt(protection);
    await fixture.library.undo();

    expect((await fixture.item(item.id)).title, title);
  });

  test('commands wait until the data are encrypted', () async {
    final fixture = await LibraryFixture.create();
    final item = await addCanary(fixture);

    final (_, _, read) = await (
      fixture.library.encrypt(protection),
      fixture.library.updateItem(item.id, const ItemEdit(title: 'Other')),
      fixture.library.item(item.id),
    ).wait;

    expect(read!.title, 'Other');
    await fixture.reopen(password);
    expect((await fixture.item(item.id)).title, 'Other');
  });

  test('nothing changes if the current password is wrong', () async {
    final fixture = await LibraryFixture.create(protection: protection);
    final library = fixture.library;
    final item = await addCanary(fixture);

    for (final change in <Future<void> Function()>[
      () => library.changePassword(newPassword, current: newPassword),
      () => library.changeRecoveryKey(recoveryKey, current: newPassword),
      () => library.decrypt(current: newPassword),
      () => library.encryptAgain(
        newProtection,
        current: newPassword,
        deleteBackups: true,
      ),
    ]) {
      await expectLater(change(), isWrong);
      expect(await fixture.item(item.id), item);
    }

    expect(backups(fixture), isEmpty);
    await fixture.reopen(password);
  });

  test('refuses changes that do not fit the state', () async {
    final plain = await LibraryFixture.create();
    await expectLater(
      plain.library.decrypt(current: password),
      throwsStateError,
    );
    await expectLater(
      plain.library.changePassword(newPassword, current: password),
      throwsStateError,
    );
    await addCanary(plain);

    final encrypted = await LibraryFixture.create(protection: protection);
    await expectLater(encrypted.library.encrypt(protection), throwsStateError);
    await addCanary(encrypted);
  });

  test('the old data stay open if the new ones cannot be written', () async {
    final fixture = await LibraryFixture.create();
    final item = await addCanary(fixture);
    // The new file cannot be written then, as if the disk was full.
    final blocker = Directory(fixture.path('$bootstrapName.new'))..createSync();

    await expectLater(
      fixture.library.encrypt(protection),
      throwsA(
        isA<StorageException>()
            .having((e) => e.problem, 'problem', StorageProblem.unavailable)
            .having((e) => '$e', 'text', isNot(contains('anary'))),
      ),
    );
    blocker.deleteSync();

    expect(await fixture.item(item.id), item);
    expect(await MediaLibrary.stateOf(fixture.folder), LibraryState.open);
    // No readable backup was made before.
    expect(readableFiles(fixture), [databaseName]);
    expect(File(fixture.path('$databaseName.new')).existsSync(), isFalse);
    await fixture.library.encrypt(protection);
    expect(await fixture.item(item.id), item);
  });

  test('damaged data leave nothing on the console', () async {
    final fixture = await LibraryFixture.create(protection: protection);
    await addCanary(fixture);
    await fixture.library.close();
    final folder = Directory.systemTemp.createTempSync('movietracker-test-');
    addTearDown(() => folder.deleteSync(recursive: true));
    final bytes = File(fixture.path(databaseName)).readAsBytesSync();
    bytes[2000] ^= 1;
    File(join(folder.path, databaseName)).writeAsBytesSync(bytes);
    File(fixture.path(bootstrapName))
        .copySync(join(folder.path, bootstrapName));

    final result = await Process.run(Platform.resolvedExecutable, [
      'test/open_damaged_data.dart',
      folder.path,
      password.text,
    ]);

    // SQLCipher would write several lines about the damage.
    expect('${result.stdout}${result.stderr}'.trim(), 'problem: damaged');
  });

  group('files that do not fit are refused:', () {
    late LibraryFixture fixture;
    late File database;
    late File bootstrap;

    setUp(() async {
      fixture = await LibraryFixture.create(protection: protection);
      await addCanary(fixture);
      await fixture.library.close();
      database = File(fixture.path(databaseName));
      bootstrap = File(fixture.path(bootstrapName));
    });

    Future<void> refuses(StorageProblem problem) async {
      Map<String, Uint8List> content() => {
        for (final file in allFiles(fixture)) file.path: file.readAsBytesSync(),
      };
      final before = content();
      await expectLater(fixture.reopen(password), throwsProblem(problem));
      expect(content(), before);
    }

    test('no bootstrap file', () async {
      bootstrap.deleteSync();
      await refuses(StorageProblem.keysMissing);
    });

    test('a damaged bootstrap file', () async {
      bootstrap.writeAsStringSync('{');
      await refuses(StorageProblem.keysMissing);
    });

    test('a bootstrap file without encryption', () async {
      final plain = await LibraryFixture.create();
      File(plain.path(bootstrapName)).copySync(bootstrap.path);
      await refuses(StorageProblem.damaged);
    });

    test('a database without encryption', () async {
      final plain = await LibraryFixture.create();
      await plain.library.close();
      File(plain.path(databaseName)).copySync(database.path);
      await refuses(StorageProblem.keysMissing);
    });

    test('no database', () async {
      database.deleteSync();
      await refuses(StorageProblem.databaseMissing);
    });

    test('a changed page', () async {
      final original = database.readAsBytesSync();
      for (var page = 0; page < original.length ~/ 4096; page++) {
        database.writeAsBytesSync(
          Uint8List.fromList(original)..[page * 4096 + 2000] ^= 1,
        );
        await refuses(StorageProblem.damaged);
      }
    });

    test('a database that is cut off', () async {
      final bytes = database.readAsBytesSync();
      database.writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 8192 * 4096));
      await refuses(StorageProblem.damaged);
    });
  });
}
