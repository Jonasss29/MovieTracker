import 'dart:async';

import 'package:movietracker_core/src/data_folder.dart';
import 'package:movietracker_core/src/database/backup.dart';
import 'package:movietracker_core/src/database/database.dart';
import 'package:movietracker_core/src/database/library_change.dart';
import 'package:movietracker_core/src/database/open_database.dart';
import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/encryption/bootstrap.dart';
import 'package:movietracker_core/src/encryption/secret.dart';
import 'package:movietracker_core/src/item_input.dart';
import 'package:movietracker_core/src/item_rules.dart';
import 'package:movietracker_core/src/media_item.dart';
import 'package:movietracker_core/src/media_status.dart';
import 'package:movietracker_core/src/setting.dart';
import 'package:movietracker_core/src/storage_exception.dart';
import 'package:movietracker_core/src/tag.dart';
import 'package:movietracker_core/src/tagged_item.dart';
import 'package:movietracker_core/src/uuid.dart';
import 'package:movietracker_core/src/viewing.dart';

/// What a command has done to the status. [viewingId] is there if it has added
/// a viewing, so that the user can still change its day.
typedef StatusChange = ({MediaStatus status, String? viewingId});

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
  final _history = <({String mediaId, List<UndoStep> steps})>[];

  Future<void> _lastCommand = Future.value();

  /// Sends the id of the media item after every change. Streams of the database
  /// itself would end when [_convert] replaces it.
  final _changes = StreamController<String>.broadcast();

  /// Waits for running commands.
  Future<void> close() => _inOrder(() async {
    await _database.close();
    await _changes.close();
  });

  /// The day on the clock of the library, which all commands use.
  Day get today => Day.of(_now());

  /// All media items that have not been deleted, the newest first: once at the
  /// beginning and again after every change, until the library is closed.
  Stream<List<TaggedItem>> watchItems() => Stream.multi((listener) {
    // Null if the last attempt to read them has failed.
    List<TaggedItem>? entries;

    // Reading everything again after every change would take too long.
    Future<List<TaggedItem>> read(String? changedId) async {
      final known = entries;
      entries = null;
      return entries = known == null || changedId == null
          ? await _database.allTaggedItems()
          : _withChange(
              known,
              changedId,
              await _database.findTaggedItem(changedId),
            );
    }

    Future<void> send([String? changedId]) async {
      try {
        listener.add(await _inOrder(() => guardStorage(() => read(changedId))));
      } on StorageException catch (error, stackTrace) {
        listener.addError(error, stackTrace);
      }
    }

    final changes = _changes.stream.listen(
      (id) => unawaited(send(id)),
      onDone: listener.close,
    );
    listener.onCancel = changes.cancel;
    unawaited(send());
  });

  /// Null if there is no such media item or if it has been deleted.
  Future<MediaItem?> item(String id) =>
      _inOrder(() => guardStorage(() => _database.findItem(id)));

  /// Every time the user has watched the media item, oldest first. The ones
  /// without a day come before all others.
  Future<List<Viewing>> viewings(String mediaId) =>
      _inOrder(() => guardStorage(() => _database.viewingsOf(mediaId)));

  /// The first one added comes first.
  Future<List<Tag>> tags(String mediaId) =>
      _inOrder(() => guardStorage(() => _database.tagsOf(mediaId)));

  /// Null if it has never been saved.
  Future<String?> setting(Setting setting) =>
      _inOrder(() => guardStorage(() => _database.findSetting(setting.key)));

  /// Null removes the setting, and its old value cannot be found in the file
  /// anymore. Not part of what [undo] takes back (SPEC.md §7).
  Future<void> saveSetting(Setting setting, String? value) => _inOrder(
    () => guardStorage(
      () => value == null
          ? _database.removeSetting(setting.key)
          : _database.saveSetting(setting.key, value),
    ),
  );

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
    for (final name in input.tags) {
      await change.addTag(item.id, toTagName(name));
    }
    return item.id;
  });

  /// Returns false if [edit] changes nothing.
  ///
  /// With [joinPrevious], [undo] takes this back together with the change
  /// before, as long as that was one of the same media item (SPEC.md §4.4).
  Future<bool> updateItem(
    String id,
    ItemEdit edit, {
    bool joinPrevious = false,
  }) => _change(joinPrevious: joinPrevious, (change) async {
    final before = await _get(id);
    final after = editItem(before, edit, today: change.today, now: change.now);
    if (after == before) return false;
    await change.saveItem(after, before: before);
    return true;
  });

  /// Goes to another episode of a series. Returns false if there is none
  /// before the current one.
  Future<bool> stepEpisode(String id, EpisodeStep step) =>
      _change((change) async {
        final before = await _get(id);
        final after = withEpisodeStep(before, step, change.today);
        if (after == before) return false;
        await change.saveItem(after, before: before);
        return true;
      });

  /// Changes everything that depends on the status as well (SPEC.md §2.2).
  /// Returns null if the media item already has this [status].
  Future<StatusChange?> setStatus(String id, MediaStatus status) =>
      _change((change) async {
        final before = await _get(id);
        if (status == before.status) return null;
        if (!status.isAllowedFor(before.type)) {
          throw const InvalidItemException([
            (field: ItemField.status, reason: InvalidReason.notApplicable),
          ]);
        }
        return _moveTo(change, before, status);
      });

  /// Does what comes next after the current status (SPEC.md §4.3). What was
  /// watched starts again from the beginning.
  Future<StatusChange> takeNextStep(String id) => _change((change) async {
    final before = await _get(id);
    return _moveTo(
      change,
      before,
      before.status.next,
      fromStart: before.status == MediaStatus.watched,
    );
  });

  /// Lets a series that has just been watched wait for its next season
  /// instead. Removes the viewing [viewingId] that came with it and joins the
  /// change before, see [updateItem] (SPEC.md §4.4).
  Future<void> expectMoreEpisodes(String id, {required String viewingId}) =>
      _change(joinPrevious: true, (change) async {
        final before = await _get(id);
        final viewing = await _getViewing(viewingId);
        if (before.status != MediaStatus.watched || viewing.mediaId != id) {
          throw StateError('The media item has not been watched');
        }
        final after = withMoreEpisodes(
          before,
          today: change.today,
          now: change.now,
        );
        await change.saveViewing(viewing.deleted(change.now), before: viewing);
        await change.saveItem(after, before: before);
      });

  /// Adds a viewing from today, whatever the status is. Returns its id.
  Future<String> addViewing(String mediaId) => _change((change) async {
    final before = await _get(mediaId);
    final viewing = await change.addViewing(mediaId, change.today);
    await _saveAfterViewings(change, before);
    return viewing.id;
  });

  /// Changes the day of a viewing. Null if the user does not know it. Returns
  /// false if it is the same as before.
  ///
  /// For [joinPrevious] see [updateItem].
  Future<bool> updateViewing(
    String id,
    Day? completedOn, {
    bool joinPrevious = false,
  }) => _change(joinPrevious: joinPrevious, (change) async {
    final viewing = await _getViewing(id);
    final before = await _get(viewing.mediaId);
    if (completedOn == viewing.completedOn) return false;
    if (completedOn != null) {
      if (watchedOnProblem(completedOn, change.today) case final reason?) {
        throw InvalidItemException([
          (field: ItemField.completedOn, reason: reason),
        ]);
      }
    }
    await change.saveViewing(
      viewing.copyWith(updatedAt: change.now, completedOn: () => completedOn),
      before: viewing,
    );
    await _saveAfterViewings(change, before);
    return true;
  });

  Future<void> removeViewing(String id) => _change((change) async {
    final viewing = await _getViewing(id);
    final before = await _get(viewing.mediaId);
    await change.saveViewing(viewing.deleted(change.now), before: viewing);
    await _saveAfterViewings(change, before);
  });

  /// Creates the tag if there is none with this [name]. Returns false if the
  /// media item already has it.
  Future<bool> addTag(String mediaId, String name) => _change((change) async {
    final item = await _get(mediaId);
    if (!await change.addTag(mediaId, toTagName(name))) return false;
    await change.saveItem(item, before: item);
    return true;
  });

  /// Takes the tag from the media item. The tag itself stays. Returns false if
  /// the media item does not have it.
  Future<bool> removeTag(String mediaId, String tagId) =>
      _change((change) async {
        final item = await _get(mediaId);
        if (!await change.removeTag(mediaId, tagId)) return false;
        await change.saveItem(item, before: item);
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
        for (final step in _history.last.steps.reversed) {
          await step(_database, now);
        }
      });
      _changes.add(_history.removeLast().mediaId);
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

  Future<MediaItem> _get(String id) async =>
      await _database.findItem(id) ?? (throw StateError('No such media item'));

  Future<Viewing> _getViewing(String id) async =>
      await _database.findViewing(id) ?? (throw StateError('No such viewing'));

  Future<StatusChange> _moveTo(
    LibraryChange change,
    MediaItem before,
    MediaStatus status, {
    bool fromStart = false,
  }) async {
    final viewing = status == MediaStatus.watched
        ? await change.addViewing(before.id, change.today)
        : null;
    final after = withStatus(
      fromStart ? fromBeginning(before) : before,
      status,
      today: change.today,
      now: change.now,
      lastCompletedOn: await _lastCompletedOn(before.id),
    );
    await change.saveItem(after, before: before);
    return (status: status, viewingId: viewing?.id);
  }

  /// Saves the media item whose viewings have changed. Only if it is watched,
  /// its day follows from them (SPEC.md §2.3).
  Future<void> _saveAfterViewings(
    LibraryChange change,
    MediaItem before,
  ) async {
    final day = before.status == MediaStatus.watched
        ? await _lastCompletedOn(before.id)
        : before.lastWatchedOn;
    await change.saveItem(
      before.copyWith(lastWatchedOn: () => day),
      before: before,
    );
  }

  Future<Day?> _lastCompletedOn(String mediaId) async =>
      (await _database.viewingsOf(mediaId)).lastOrNull?.completedOn;

  /// Runs [action] as one change that can be undone. For [joinPrevious] see
  /// [updateItem].
  Future<T> _change<T>(
    Future<T> Function(LibraryChange change) action, {
    bool joinPrevious = false,
  }) => _inOrder(
    () => guardStorage(() async {
      final change = LibraryChange(_database, _now());
      final result = await _database.transaction(() => action(change));
      final LibraryChange(:mediaId, :steps) = change;
      if (mediaId == null) return result;
      if (joinPrevious && _history.lastOrNull?.mediaId == mediaId) {
        _history.last.steps.addAll(steps);
      } else {
        _history.add((mediaId: mediaId, steps: steps));
        if (_history.length > _undoLimit) _history.removeAt(0);
      }
      _changes.add(mediaId);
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

/// Replaces the media item [id] by [changed], which is null if it is gone.
List<TaggedItem> _withChange(
  List<TaggedItem> entries,
  String id,
  TaggedItem? changed,
) {
  final others = [
    for (final entry in entries)
      if (entry.item.id != id) entry,
  ];
  if (changed == null) return others;
  // The newest first, just like in the database.
  final index = others.indexWhere((other) {
    final times = changed.item.createdAt.compareTo(other.item.createdAt);
    return times > 0 || times == 0 && id.compareTo(other.item.id) < 0;
  });
  return others..insert(index < 0 ? others.length : index, changed);
}
