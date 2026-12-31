import 'dart:convert';
import 'dart:io';

import 'package:movietracker_core/movietracker_core.dart';
import 'package:movietracker_core/src/database/backup.dart';
import 'package:movietracker_core/src/database/data_files.dart';
import 'package:movietracker_core/src/database/database.dart';
import 'package:movietracker_core/src/database/open_database.dart';
import 'package:movietracker_core/src/encryption/bootstrap.dart';
import 'package:movietracker_core/src/paths.dart';
import 'package:sodium/sodium_sumo.dart';
import 'package:test/test.dart';

import 'file_steps.dart';
import 'library_fixture.dart';

/// Every change of the encryption, stopped before each of its steps
/// (SECURITY-CONCEPT.md §6).
void main() {
  const title = 'Canary Title';
  final now = DateTime.utc(2026, 12, 31, 12);
  final first = Protection(
    Password('first'),
    RecoveryKey.generate(),
    cost: cheap,
  );
  final second = Protection(
    Password('second'),
    RecoveryKey.generate(),
    cost: cheap,
  );

  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync('movietracker-test-'));
  tearDown(() => temp.deleteSync(recursive: true));

  Future<void> prepare(String folder, Secret? secret) async => dispose(
    await prepareDatabase(
      folder,
      secret,
      now,
      AppDatabase.currentVersion,
      AppDatabase.new,
    ),
  );

  SecureKey? keyOf(String folder, Secret? secret) => secret == null
      ? null
      : (DataFiles(folder).settle()! as EncryptedBootstrap).unlock(secret);

  /// Converts the data as `MediaLibrary` does, but in this isolate.
  Future<void> convert(
    String folder,
    Secret? current,
    Protection? next, {
    BackupCleanup? cleanup,
  }) async {
    final key = keyOf(folder, current);
    try {
      await writeConverted(
        folder,
        key,
        next,
        next == null ? now : null,
        cleanup,
      );
    } finally {
      key?.dispose();
    }
    await prepare(folder, next?.password);
  }

  /// Each with the data before and after.
  final changes =
      <
        ({
          String name,
          Protection? before,
          Protection? after,
          Future<void> Function(String folder) run,
        })
      >[
        (
          name: 'encrypt',
          before: null,
          after: first,
          run: (folder) =>
              convert(folder, null, first, cleanup: BackupCleanup.plain),
        ),
        (
          name: 'decrypt',
          before: first,
          after: null,
          run: (folder) => convert(folder, first.password, null),
        ),
        (
          name: 'encrypt again',
          before: first,
          after: second,
          run: (folder) => convert(
            folder,
            first.password,
            second,
            cleanup: BackupCleanup.others,
          ),
        ),
        (
          name: 'change the password',
          before: first,
          after: second,
          run: (folder) async => writeSecrets(
            folder,
            first.password,
            second.password,
            second.recoveryKey,
            cheap,
          ),
        ),
      ];

  /// Returns the title of the only media item. [secrets] are tried in turn.
  Future<(String?, Secret?)> read(String path, List<Secret?> secrets) async {
    final folder = DataFolder.open(path);
    try {
      for (final secret in secrets) {
        final MediaLibrary library;
        try {
          library = await MediaLibrary.open(
            folder,
            appVersion: '0.1.0',
            secret: secret,
          );
        } on WrongSecretException {
          continue;
        }
        final item = await library.item(_id);
        await library.close();
        return (item?.title, secret);
      }
      throw StateError('No secret fits');
    } finally {
      folder.close();
    }
  }

  /// Creates data with a media item and two backups.
  Future<String> createData(String name, Protection? protection) async {
    final path = join(temp.path, name);
    await createDatabase(
      path,
      protection: protection,
      create: _withItem(title),
    );
    createBackup(path, DateTime.utc(2026));
    createBackup(path, DateTime.utc(2027));
    return path;
  }

  /// What must be true, no matter where the change has stopped.
  Future<void> expectUsable(
    String path,
    Protection? before,
    Protection? after,
    String reason,
  ) async {
    final (found, secret) = await read(path, [
      after?.password,
      if (before != after) before?.password,
    ]);
    expect(found, title, reason: reason);

    final files = Directory(path).listSync(recursive: true).whereType<File>();
    expect(
      files.map((file) => nameOf(file.path)),
      isNot(contains(anyOf(endsWith('.new'), endsWith('-journal')))),
      reason: reason,
    );
    final state = await readState(path);
    if (state == LibraryState.open) {
      expect([before, after], contains(null), reason: reason);
    } else {
      expect(secret, isNotNull, reason: reason);
    }
    if (state == LibraryState.locked) {
      // It catches up with the backups that had to go.
      for (final file in files.where((f) => nameOf(f.path) != '.lock')) {
        expect(
          latin1.decode(file.readAsBytesSync()),
          isNot(contains('Canary')),
          reason: '$reason: ${file.path}',
        );
      }
      final bootstrap = File(join(path, bootstrapName)).readAsStringSync();
      final id = DataFiles(path).databaseId;
      for (final file in files) {
        final folder = file.parent.path;
        if (nameOf(file.path) != bootstrapName) continue;
        if (DataFiles(folder).databaseId != id) continue;
        expect(file.readAsStringSync(), bootstrap, reason: reason);
      }
    }
  }

  for (final (:name, :before, :after, :run) in changes) {
    group(name, () {
      test('stopped before every step', () async {
        final path = await createData('data', before);
        final copies = <String>[];
        await IOOverrides.runWithIOOverrides(
          () => run(path),
          FileSteps(() {
            copies.add(join(temp.path, 'stopped-${copies.length}'));
            _copy(path, copies.last);
          }),
        );
        final backups = Directory(join(path, 'backups'))
            .listSync()
            .map((entry) => nameOf(entry.path));
        // Otherwise the test would miss the most important part.
        expect(copies, hasLength(greaterThan(4)));
        await expectUsable(path, before, after, 'finished');
        expect(
          await readState(path),
          after == null ? LibraryState.open : LibraryState.locked,
        );
        await read(path, [after?.password]);
        expect(backups, name.startsWith('encrypt') ? isEmpty : isNotEmpty);

        var swaps = 0;
        for (final (index, copy) in copies.indexed) {
          final files = DataFiles(copy);
          final hasNextDatabase = files.nextDatabase.existsSync();
          final nextBootstrap = File('${files.bootstrap.path}.new');

          if (hasNextDatabase && !nextBootstrap.existsSync()) {
            // Stopped while SQLite was still writing.
            final half = '$copy-half';
            _copy(copy, half);
            final file = DataFiles(half).nextDatabase;
            final bytes = file.readAsBytesSync();
            file.writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 3));
            File('${file.path}-journal').writeAsStringSync('unfinished');
            await expectUsable(half, before, after, 'half before step $index');
          }
          if (hasNextDatabase && nextBootstrap.existsSync()) {
            // The file system has saved the last two steps the other way round.
            swaps++;
            final swapped = '$copy-swapped';
            _copy(copy, swapped);
            File(join(swapped, nameOf(nextBootstrap.path)))
                .renameSync(DataFiles(swapped).bootstrap.path);
            await expectUsable(
              swapped,
              before,
              after,
              'swapped at step $index',
            );
          }
          await expectUsable(copy, before, after, 'before step $index');
        }
        expect(swaps, name == 'change the password' ? 0 : greaterThan(0));
      });

      test('failed in every step', () async {
        final source = await createData('data', before);
        for (var failing = 0; ; failing++) {
          final path = join(temp.path, 'failed-$failing');
          _copy(source, path);
          var step = 0;
          try {
            await IOOverrides.runWithIOOverrides(
              () => run(path),
              FileSteps(() {
                if (step++ == failing) {
                  throw FileSystemException('Test', path, const OSError('', 5));
                }
              }),
            );
          } on FileSystemException {
            // Not every step is important enough to give up.
          }
          await expectUsable(path, before, after, 'failed in step $failing');
          // The change has fewer steps than that.
          if (step <= failing) break;
        }
      });
    });
  }

  for (final protection in [first, null]) {
    final kind = protection == null ? 'plain' : 'encrypted';
    test('create $kind data, stopped before every step', () async {
      final path = join(temp.path, 'data');
      Directory(path).createSync();
      final copies = <String>[];
      await IOOverrides.runWithIOOverrides(
        () => writeNewDatabase(path, protection, _withItem(title)),
        FileSteps(() {
          copies.add(join(temp.path, 'stopped-${copies.length}'));
          _copy(path, copies.last);
        }),
      );
      await expectUsable(path, null, protection, 'finished');
      expect(copies, hasLength(greaterThan(2)));

      var empty = 0;
      for (final (index, copy) in copies.indexed) {
        if (await readState(copy) == LibraryState.empty) {
          // The next start begins from the beginning (SPEC.md §10.1).
          empty++;
          expect(Directory(copy).listSync(), isEmpty);
        } else {
          await expectUsable(copy, protection, protection, 'step $index');
        }
      }
      expect(empty, inExclusiveRange(0, copies.length));
    });
  }
}

const _id = 'only';

/// Creates every new database with one media item.
DatabaseFactory _withItem(String title) => (executor) {
  final database = AppDatabase(executor);
  // Runs before anything else, because the database does one after the other.
  database
      .saveItem(
        MediaItem(
          id: _id,
          type: MediaType.movie,
          title: title,
          status: MediaStatus.watchlist,
          statusChangedAt: DateTime.utc(2026),
          favorite: false,
          releaseHintHidden: false,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      )
      .ignore();
  return database;
};

void dispose(TransferrableSecureKey? key) {
  if (key != null) sodium.materializeTransferrableSecureKey(key).dispose();
}

void _copy(String source, String target) {
  Directory(target).createSync();
  for (final entry in Directory(source).listSync()) {
    final path = join(target, nameOf(entry.path));
    if (entry is Directory) _copy(entry.path, path);
    if (entry is File) entry.copySync(path);
  }
}
