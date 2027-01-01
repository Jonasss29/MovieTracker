import 'dart:async';

import 'package:drift/drift.dart';
import 'package:movietracker_core/src/data_folder.dart';
import 'package:movietracker_core/src/database/backup.dart';
import 'package:movietracker_core/src/database/database.dart';
import 'package:movietracker_core/src/database/open_database.dart';
import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/encryption/bootstrap.dart';
import 'package:movietracker_core/src/encryption/secret.dart';
import 'package:movietracker_core/src/item_input.dart';
import 'package:movietracker_core/src/item_rules.dart';
import 'package:movietracker_core/src/media_item.dart';
import 'package:movietracker_core/src/media_status.dart';
import 'package:movietracker_core/src/storage_exception.dart';
import 'package:movietracker_core/src/uuid.dart';
import 'package:movietracker_core/src/viewing.dart';

/// All movies and series of the user. The only way to read and change them
/// (PLAN.md §2.2).
///
/// Every command is saved completely or not at all. It throws an
/// [InvalidItemException] if a value is not allowed and a [StorageException] if
/// it could not be saved.
class MediaLibrary {
  MediaLibrary._(this._database, this._folder, this._appVersion, this._now);

  /// Whether [folder] has data, and whether [open] needs a secret for them.
  ///
  /// Throws a [StorageException] if the data cannot be used.
  static Future<LibraryState> stateOf(DataFolder folder) =>
      readState(folder.path);

  /// Creates the data in [folder], which has to be empty. If there is a
  /// [protection], they are never written without encryption.
  static Future<void> create(DataFolder folder, {Protection? protection}) =>
      createDatabase(folder.path, protection: protection);

  /// Opens the data in [folder].
  ///
  /// [appVersion] is what an older app names if it cannot read the data
  /// anymore. Tests replace the clock with [now].
  ///
  /// Throws a [WrongSecretException] if [secret] is missing or does not open the
  /// data, and a [StorageException] if they cannot be used.
  static Future<MediaLibrary> open(
    DataFolder folder, {
    required String appVersion,
    Secret? secret,
    DateTime Function() now = DateTime.now,
  }) async => MediaLibrary._(
    await openDatabase(
      folder.path,
      appVersion: appVersion,
      now: now(),
      secret: secret,
    ),
    folder.path,
    appVersion,
    now,
  );

  /// SPEC.md §7.
  static const _undoLimit = 200;

  AppDatabase _database;
  final String _folder;
  final String _appVersion;
  final DateTime Function() _now;

  /// The last changes, each as the steps that take it back. Only in memory.
  final _history = <List<_Step>>[];

  Future<void> _lastCommand = Future.value();

  /// Fires after every change. Streams of the database itself would end when
  /// [_convert] replaces it.
  final _changes = StreamController<void>.broadcast();

  /// Waits for running commands.
  Future<void> close() => _inOrder(() async {
    await _database.close();
    await _changes.close();
  });

  /// All media items that have not been deleted, the newest first: once at the
  /// beginning and again after every change, until the library is closed.
  Stream<List<MediaItem>> watchItems() => Stream.multi((listener) {
    Future<void> send() async {
      try {
        listener.add(await _inOrder(() => guardStorage(_items)));
      } on StorageException catch (error, stackTrace) {
        listener.addError(error, stackTrace);
      }
    }

    final changes = _changes.stream.listen(
      (_) => unawaited(send()),
      onDone: listener.close,
    );
    listener.onCancel = changes.cancel;
    unawaited(send());
  });

  /// Null if there is no such media item or if it has been deleted.
  Future<MediaItem?> item(String id) =>
      _inOrder(() => guardStorage(() => _find(id)));

  /// Every time the user has watched the media item, oldest first. The ones
  /// without a day come before all others.
  Future<List<Viewing>> viewings(String mediaId) =>
      _inOrder(() => guardStorage(() => _viewings(mediaId)));

  /// Returns the id of the new media item.
  Future<String> createItem(NewItem input) => _change((change) async {
    final item = buildItem(
      input,
      id: newUuid(),
      today: change.today,
      now: change.now,
    );
    await change.saveItem(item);
    if (item.status == MediaStatus.watched) {
      await change.addViewing(item.id, input.completedOn);
    }
    return item.id;
  });

  /// Returns false if [edit] changes nothing.
  Future<bool> updateItem(String id, ItemEdit edit) => _change((change) async {
    final before = await _get(id);
    final after = editItem(before, edit, today: change.today, now: change.now);
    if (after == before) return false;
    await change.saveItem(after, before: before);
    return true;
  });

  /// Changes everything that depends on the status as well (SPEC.md §2.2).
  /// Returns false if the media item already has this [status].
  Future<bool> setStatus(String id, MediaStatus status) =>
      _change((change) async {
        final before = await _get(id);
        if (status == before.status) return false;
        if (!status.isAllowedFor(before.type)) {
          throw const InvalidItemException([
            (field: ItemField.status, reason: InvalidReason.notApplicable),
          ]);
        }
        if (status == MediaStatus.watched) {
          await change.addViewing(id, change.today);
        }
        final after = withStatus(
          before,
          status,
          today: change.today,
          now: change.now,
          lastCompletedOn: (await _viewings(id)).lastOrNull?.completedOn,
        );
        await change.saveItem(after, before: before);
        return true;
      });

  Future<void> deleteItem(String id) => _change((change) async {
    final before = await _get(id);
    await change.saveItem(
      before.copyWith(deletedAt: () => change.now),
      before: before,
    );
  });

  /// Takes the last change back, which is a change itself (SPEC.md §7).
  /// Returns false if there is none.
  Future<bool> undo() => _inOrder(
    () => guardStorage(() async {
      if (_history.isEmpty) return false;
      final now = _now();
      await _database.transaction(() async {
        for (final step in _history.last.reversed) {
          await step(_database, now);
        }
      });
      _history.removeLast();
      _changes.add(null);
      return true;
    }),
  );

  /// Encrypts the data, which are not encrypted yet. Deletes the backups that
  /// are not encrypted, and creates none, because it would be readable as well.
  Future<void> encrypt(Protection protection) =>
      _convert(current: null, next: protection, cleanup: BackupCleanup.plain);

  /// Encrypts the data again with a new key. Neither old copies nor old
  /// passwords are of any use for them then.
  ///
  /// [deleteBackups] deletes the backups that still have an old key.
  ///
  /// Throws a [WrongSecretException] if [current] is wrong.
  Future<void> encryptAgain(
    Protection protection, {
    required Secret current,
    required bool deleteBackups,
  }) => _convert(
    current: current,
    next: protection,
    cleanup: deleteBackups ? BackupCleanup.others : null,
  );

  /// Saves the data without encryption. Creates a backup before, which stays
  /// encrypted.
  ///
  /// Throws a [WrongSecretException] if [current] is wrong.
  Future<void> decrypt({required Secret current}) =>
      _convert(current: current, next: null);

  /// Also changes the password of the backups with the same key. [current] can
  /// be the recovery key if the user has forgotten the old password.
  ///
  /// Throws a [WrongSecretException] if [current] is wrong.
  Future<void> changePassword(
    Password password, {
    required Secret current,
    KdfCost cost = KdfCost.standard,
  }) => _inOrder(
    () => changeSecrets(
      _folder,
      current: current,
      password: password,
      cost: cost,
    ),
  );

  /// The old recovery key does not open the data anymore, nor the backups with
  /// the same key.
  ///
  /// Throws a [WrongSecretException] if [current] is wrong.
  Future<void> changeRecoveryKey(
    RecoveryKey recoveryKey, {
    required Secret current,
  }) => _inOrder(
    () => changeSecrets(_folder, current: current, recoveryKey: recoveryKey),
  );

  /// Writes the data again. If that fails, the old ones stay open. If they
  /// cannot be opened either, the library is closed.
  Future<void> _convert({
    required Secret? current,
    required Protection? next,
    BackupCleanup? cleanup,
  }) => _inOrder(() async {
    final isEncrypted = await readState(_folder) == LibraryState.locked;
    if (isEncrypted != (current != null)) {
      throw StateError('The data are ${isEncrypted ? '' : 'not '}encrypted');
    }
    // While the database is still open, because the secret can be wrong.
    final key = current == null ? null : await unlockDatabase(_folder, current);
    await _database.close();
    try {
      await convertDatabase(
        _folder,
        key: key,
        protection: next,
        backupTime: next == null ? _now() : null,
        cleanup: cleanup,
      );
    } on Object {
      try {
        _database = await _reopen(current);
      } on WrongSecretException {
        // It has failed so late that the new data are in place.
        _database = await _reopen(next?.password);
      }
      rethrow;
    }
    _database = await _reopen(next?.password);
  });

  Future<AppDatabase> _reopen(Secret? secret) => openDatabase(
    _folder,
    appVersion: _appVersion,
    now: _now(),
    secret: secret,
  );

  Future<List<MediaItem>> _items() =>
      (_database.select(_database.mediaItems)
            ..where((row) => row.deletedAt.isNull())
            ..orderBy([
              (row) => OrderingTerm.desc(row.createdAt),
              (row) => OrderingTerm(expression: row.id),
            ]))
          .get();

  Future<MediaItem?> _find(String id) =>
      (_database.select(_database.mediaItems)
            ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
          .getSingleOrNull();

  Future<MediaItem> _get(String id) async =>
      await _find(id) ?? (throw StateError('No such media item'));

  Future<List<Viewing>> _viewings(String mediaId) =>
      (_database.select(_database.viewings)
            ..where((row) => row.mediaId.equals(mediaId))
            ..where((row) => row.deletedAt.isNull())
            ..orderBy([
              (row) => OrderingTerm(expression: row.completedOn),
              (row) => OrderingTerm(expression: row.createdAt),
            ]))
          .get();

  /// Runs [action] as one change that can be undone.
  Future<T> _change<T>(Future<T> Function(_Change change) action) => _inOrder(
    () => guardStorage(() async {
      final change = _Change(_database, _now());
      final result = await _database.transaction(() => action(change));
      if (change.steps.isNotEmpty) {
        _history.add(change.steps);
        if (_history.length > _undoLimit) _history.removeAt(0);
        _changes.add(null);
      }
      return result;
    }),
  );

  /// Runs one command after the other, so that [_history] has the same order as
  /// the changes in the database.
  Future<T> _inOrder<T>(Future<T> Function() action) {
    final result = _lastCommand.then((_) => action());
    _lastCommand = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}

/// The database can be another one than before, see [MediaLibrary._convert].
typedef _Step = Future<void> Function(AppDatabase database, DateTime now);

/// Saves the parts of one change and remembers how to take them back.
class _Change {
  _Change(this._database, this.now) : today = Day.of(now);

  final AppDatabase _database;
  final DateTime now;
  final Day today;
  final steps = <_Step>[];

  /// [before] is missing if [item] is new.
  Future<void> saveItem(MediaItem item, {MediaItem? before}) async {
    await _database.saveItem(item.copyWith(updatedAt: now));
    steps.add(
      (database, now) => database.saveItem(
        (before ?? item.copyWith(deletedAt: () => now)).copyWith(
          updatedAt: now,
        ),
      ),
    );
  }

  Future<void> addViewing(String mediaId, Day? completedOn) async {
    final viewing = Viewing(
      id: newUuid(),
      mediaId: mediaId,
      completedOn: completedOn,
      createdAt: now,
      updatedAt: now,
    );
    await _database.saveViewing(viewing);
    steps.add((database, now) => database.saveViewing(viewing.deleted(now)));
  }
}
