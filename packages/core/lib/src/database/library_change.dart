import 'package:movietracker_core/src/database/database.dart';
import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/media_item.dart';
import 'package:movietracker_core/src/uuid.dart';
import 'package:movietracker_core/src/viewing.dart';

/// Takes one part of a change back. The database can be another one than
/// before, because encrypting the data replaces it.
typedef UndoStep = Future<void> Function(AppDatabase database, DateTime now);

/// Saves the parts of one change and remembers how to take them back.
class LibraryChange {
  LibraryChange(this._database, this.now) : today = Day.of(now);

  final AppDatabase _database;
  final DateTime now;
  final Day today;
  final steps = <UndoStep>[];

  /// The media item that has changed. Every change saves it, because its time
  /// also stands for its viewings.
  String? mediaId;

  /// [before] is missing if [item] is new.
  Future<void> saveItem(MediaItem item, {MediaItem? before}) async {
    mediaId = item.id;
    await _database.saveItem(item.copyWith(updatedAt: now));
    steps.add(
      (database, now) => database.saveItem(
        (before ?? item.copyWith(deletedAt: () => now)).copyWith(
          updatedAt: now,
        ),
      ),
    );
  }

  Future<Viewing> addViewing(String mediaId, Day? completedOn) async {
    final viewing = Viewing(
      id: newUuid(),
      mediaId: mediaId,
      completedOn: completedOn,
      createdAt: now,
      updatedAt: now,
    );
    await _database.saveViewing(viewing);
    steps.add((database, now) => database.saveViewing(viewing.deleted(now)));
    return viewing;
  }

  Future<void> saveViewing(Viewing viewing, {required Viewing before}) async {
    await _database.saveViewing(viewing);
    steps.add(
      (database, now) => database.saveViewing(before.copyWith(updatedAt: now)),
    );
  }
}
