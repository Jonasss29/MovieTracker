import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show MigrationStrategy;
import 'package:movietracker_core/src/database/backup.dart';
import 'package:movietracker_core/src/database/data_files.dart';
import 'package:movietracker_core/src/database/database.dart';
import 'package:movietracker_core/src/database/open_database.dart';
import 'package:movietracker_core/src/database/tables.dart';
import 'package:movietracker_core/src/encryption/bootstrap.dart';
import 'package:movietracker_core/src/encryption/secret.dart';
import 'package:movietracker_core/src/storage_exception.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'library_fixture.dart' show cheap;

/// Stands in for the next version of the app.
class _NextDatabase extends AppDatabase {
  _NextDatabase(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (_, _, _) =>
        customStatement('ALTER TABLE tags ADD COLUMN color TEXT'),
  );
}

class _BrokenDatabase extends _NextDatabase {
  _BrokenDatabase(super.executor);

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (_, _, _) async {
      await customStatement('ALTER TABLE tags ADD COLUMN color TEXT');
      await customStatement('ALTER TABLE missing ADD COLUMN color TEXT');
    },
  );
}

void main() {
  late Directory folder;
  final now = DateTime.utc(2026, 12, 29, 15, 30);

  File inFolder(String name) =>
      File([folder.path, ...name.split('/')].join(Platform.pathSeparator));

  List<String> content([String name = '.']) => [
    for (final entry in Directory(inFolder(name).path).listSync())
      entry.path.split(Platform.pathSeparator).last,
  ]..sort();

  Future<AppDatabase> open({String appVersion = '0.1.0'}) =>
      openDatabase(folder.path, appVersion: appVersion, now: now);

  Future<AppDatabase> upgrade([
    DatabaseFactory create = _NextDatabase.new,
    Secret? secret,
  ]) => openDatabase(
    folder.path,
    appVersion: '0.2.0',
    now: now,
    secret: secret,
    version: 2,
    create: create,
  );

  Future<Map<String, String>> settings(AppDatabase database) async => {
    for (final row in await database.select(database.settings).get())
      row.key: row.value,
  };

  /// Reads the file without the app.
  T inspect<T>(T Function(Database database) action, [String? name]) {
    final database = sqlite3.open(inFolder(name ?? databaseName).path);
    try {
      return action(database);
    } finally {
      database.close();
    }
  }

  Matcher throwsProblem(StorageProblem problem) => throwsA(
    isA<StorageException>().having((e) => e.problem, 'problem', problem),
  );

  setUp(
    () => folder = Directory.systemTemp.createTempSync('movietracker-test-'),
  );
  tearDown(() => folder.deleteSync(recursive: true));

  Future<void> create() => createDatabase(folder.path);

  /// The only files at rest.
  const files = [bootstrapName, databaseName];

  test('creates a database and leaves only two files', () async {
    expect(await readState(folder.path), LibraryState.empty);
    await create();
    expect(await readState(folder.path), LibraryState.open);
    final database = await open();
    final first = await settings(database);
    await database.close();

    expect(content(), files);
    expect(
      first[SettingKey.deviceId],
      matches(
        RegExp(
          r'^[\da-f]{8}-[\da-f]{4}-4[\da-f]{3}-[89ab][\da-f]{3}-'
          r'[\da-f]{12}$',
        ),
      ),
    );
    expect(first[SettingKey.writtenBy], '0.1.0');
  });

  test('is not created twice, and not opened before', () async {
    await expectLater(open(), throwsStateError);
    expect(content(), isEmpty);

    await create();
    final before = inFolder(databaseName).readAsBytesSync();

    await expectLater(create(), throwsStateError);
    expect(inFolder(databaseName).readAsBytesSync(), before);
    expect(content(), files);
  });

  test('keeps the device and notes the version of the app', () async {
    await create();
    final first = await open();
    final device = (await settings(first))[SettingKey.deviceId];
    await first.close();

    final second = await open(appVersion: '0.1.1');

    expect(await settings(second), {
      SettingKey.deviceId: device,
      SettingKey.writtenBy: '0.1.1',
    });
    await second.close();
    expect(content(), files);
  });

  test('uses SQLCipher with the settings of the plan', () async {
    await create();
    final database = await open();
    Future<Object?> pragma(String name) async =>
        (await database.customSelect('PRAGMA $name').getSingle())
            .data
            .values
            .single;

    expect(await pragma('cipher_version'), startsWith('4.'));
    expect('${await pragma('cipher_memory_security')}', '1');
    expect(await pragma('journal_mode'), 'delete');
    expect(await pragma('temp_store'), 2);
    expect(await pragma('synchronous'), 3);
    expect(await pragma('secure_delete'), 1);
    expect(await pragma('foreign_keys'), 1);
    await database.close();
  });

  test('clears what an interrupted start has left', () async {
    for (final name in [
      '$databaseName-journal',
      '$databaseName.new',
      '$databaseName.new-journal',
      '$bootstrapName.new',
    ]) {
      inFolder(name).writeAsStringSync('leftover');
    }

    expect(await readState(folder.path), LibraryState.empty);
    expect(content(), isEmpty);
  });

  test('writes a missing or damaged bootstrap file again', () async {
    await create();
    final before = inFolder(bootstrapName).readAsStringSync();

    for (final damage in [
      () => inFolder(bootstrapName).deleteSync(),
      () => inFolder(bootstrapName).writeAsStringSync('{"format": 1'),
    ]) {
      damage();
      await (await open()).close();
      expect(inFolder(bootstrapName).readAsStringSync(), before);
    }
  });

  test('refuses a bootstrap file without a database', () async {
    await create();
    inFolder(databaseName).deleteSync();

    await expectLater(open(), throwsProblem(StorageProblem.databaseMissing));
    expect(content(), [bootstrapName]);
  });

  group('refuses a database', () {
    late Uint8List original;

    Future<void> refuses(StorageProblem problem) async {
      original = inFolder(databaseName).readAsBytesSync();
      await expectLater(open(), throwsProblem(problem));
      expect(inFolder(databaseName).readAsBytesSync(), original);
      expect(content(), files);
    }

    setUp(() async {
      await create();
      await (await open()).close();
    });

    test('that is empty', () async {
      inFolder(databaseName).writeAsBytesSync([]);
      await refuses(StorageProblem.damaged);
    });

    test('that is something else', () async {
      inFolder(databaseName).writeAsStringSync('text ' * 1000);
      await refuses(StorageProblem.damaged);
    });

    test('that is cut off', () async {
      final bytes = inFolder(databaseName).readAsBytesSync();
      inFolder(databaseName)
          .writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 2));
      await refuses(StorageProblem.damaged);
    });

    test('with a damaged page', () async {
      final bytes = inFolder(databaseName).readAsBytesSync();
      bytes.fillRange(4096, 8192, 0xff);
      inFolder(databaseName).writeAsBytesSync(bytes);
      await refuses(StorageProblem.damaged);
    });

    test('of a newer app, and names its version', () async {
      inspect((database) => database.userVersion = 7);
      await refuses(StorageProblem.newerVersion);

      await expectLater(
        open(),
        throwsA(
          isA<StorageException>().having((e) => e.writtenBy, 'app', '0.1.0'),
        ),
      );
    });
  });

  group('a new format', () {
    setUp(() async {
      await create();
      await (await open()).close();
    });

    List<Object?> columns(Database database) => [
      for (final row in database.select('PRAGMA table_info(tags)')) row['name'],
    ];

    test('is applied after a backup', () async {
      final before = inFolder(databaseName).readAsBytesSync();

      final database = await upgrade();
      expect((await settings(database))[SettingKey.writtenBy], '0.2.0');
      await database.close();

      expect(inspect((database) => database.userVersion), 2);
      expect(inspect(columns), contains('color'));
      expect(content(), ['backups', ...files]);
      expect(content('backups'), ['20261229-153000']);
      expect(content('backups/20261229-153000'), files);
      final backup = inFolder('backups/20261229-153000/$databaseName');
      expect(backup.readAsBytesSync(), before);
    });

    test('is applied only once', () async {
      await (await upgrade()).close();
      await (await upgrade()).close();

      expect(content('backups'), hasLength(1));
    });

    test('that fails changes nothing, and can be tried again', () async {
      final before = inFolder(databaseName).readAsBytesSync();

      await expectLater(
        upgrade(_BrokenDatabase.new),
        throwsProblem(StorageProblem.upgradeFailed),
      );
      expect(inFolder(databaseName).readAsBytesSync(), before);
      expect(content(), ['backups', ...files]);

      await (await upgrade()).close();
      expect(inspect(columns), contains('color'));
    });

    test('is applied to encrypted data without exposing them', () async {
      final password = Password('password');
      await convertDatabase(
        folder.path,
        key: null,
        protection: Protection(password, RecoveryKey.generate(), cost: cheap),
      );
      final before = inFolder(databaseName).readAsBytesSync();

      final database = await upgrade(_NextDatabase.new, password);
      await database.customSelect('SELECT color FROM tags').get();
      await database.close();

      const backup = 'backups/20261229-153000';
      expect(content(backup), files);
      expect(inFolder('$backup/$databaseName').readAsBytesSync(), before);
      expect(
        inFolder('$backup/$bootstrapName').readAsBytesSync(),
        inFolder(bootstrapName).readAsBytesSync(),
      );
      expect(DataFiles(folder.path).databaseId, isNot(plainDatabaseId));
      await (await upgrade(_NextDatabase.new, password)).close();
      expect(content('backups'), hasLength(1));
    });

    test('is not applied without a backup', () async {
      final before = inFolder(databaseName).readAsBytesSync();
      inFolder('backups').writeAsStringSync('in the way');

      await expectLater(upgrade(), throwsProblem(StorageProblem.upgradeFailed));

      expect(inFolder(databaseName).readAsBytesSync(), before);
    });
  });

  group('backups', () {
    setUp(() {
      inFolder(databaseName).writeAsStringSync('data');
      inFolder(bootstrapName).writeAsStringSync('{}');
    });

    test('keep the three newest and leave other folders alone', () {
      Directory(inFolder('backups/replaced').path).createSync(recursive: true);
      Directory(inFolder('backups/unfinished').path).createSync();

      for (var day = 1; day <= 5; day++) {
        createBackup(folder.path, DateTime.utc(2027, 1, day));
      }

      expect(content('backups'), [
        '20270103-000000',
        '20270104-000000',
        '20270105-000000',
        'replaced',
      ]);
    });

    test('in the same second get a number', () {
      createBackup(folder.path, now);
      createBackup(folder.path, now);

      expect(content('backups'), ['20261229-153000', '20261229-153000-2']);
    });

    test('keep the new one even if the clock was set back', () {
      for (var day = 1; day <= 3; day++) {
        createBackup(folder.path, DateTime.utc(2027, 1, day));
      }
      createBackup(folder.path, DateTime.utc(2020));

      expect(content('backups'), [
        '20200101-000000',
        '20270102-000000',
        '20270103-000000',
      ]);
    });

    test('that fail leave the old ones alone', () {
      createBackup(folder.path, now);
      inFolder(databaseName).deleteSync();

      expect(
        () => createBackup(folder.path, DateTime.utc(2027)),
        throwsA(isA<FileSystemException>()),
      );
      expect(content('backups'), contains('20261229-153000'));
    });
  });

  test('a full disk is reported without any content', () async {
    await create();
    final database = await open();
    await database.customStatement('PRAGMA max_page_count = 1');

    await expectLater(
      guardStorage(
        () => database.transaction(
          () => database.saveSetting('key', 'secret' * 100000),
        ),
      ),
      throwsA(
        isA<StorageException>()
            .having((e) => e.problem, 'problem', StorageProblem.diskFull)
            .having((e) => '$e', 'text', isNot(contains('secret'))),
      ),
    );

    await database.customStatement('PRAGMA max_page_count = 1000000');
    await database.transaction(() => database.saveSetting('key', 'value'));
    expect(await settings(database), containsPair('key', 'value'));
    await database.close();
  });
}
