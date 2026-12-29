import 'package:drift/drift.dart';
import 'package:movietracker_core/src/data_folder.dart';
import 'package:movietracker_core/src/database/database.dart';
import 'package:movietracker_core/src/database/open_database.dart';
import 'package:movietracker_core/src/dates.dart';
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
  MediaLibrary._(this._database, this._now);

  /// Opens the data in [folder] and creates them at the first start.
  ///
  /// [appVersion] is what an older app names if it cannot read the data
  /// anymore. Tests replace the clock with [now].
  ///
  /// Throws a [StorageException] if the data cannot be used.
  static Future<MediaLibrary> open(
    DataFolder folder, {
    required String appVersion,
    DateTime Function() now = DateTime.now,
  }) async => MediaLibrary._(
    await openDatabase(folder.path, appVersion: appVersion, now: now()),
    now,
  );

  /// SPEC.md §7.
  static const _undoLimit = 200;

  final AppDatabase _database;
  final DateTime Function() _now;

  /// The last changes, each as the steps that take it back. Only in memory.
  final _history = <List<_Step>>[];

  Future<void> _lastCommand = Future.value();

  /// Waits for running commands.
  Future<void> close() => _inOrder(_database.close);

  /// Null if there is no such media item or if it has been deleted.
  Future<MediaItem?> item(String id) => guardStorage(() => _find(id));

  /// Every time the user has watched the media item, oldest first. The ones
  /// without a day come before all others.
  Future<List<Viewing>> viewings(String mediaId) =>
      guardStorage(() => _viewings(mediaId));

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
          await step(now);
        }
      });
      _history.removeLast();
      return true;
    }),
  );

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

typedef _Step = Future<void> Function(DateTime now);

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
      (now) => _database.saveItem(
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
    steps.add((now) => _database.saveViewing(viewing.deleted(now)));
  }
}
