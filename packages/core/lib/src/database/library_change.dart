import 'package:drift/drift.dart';
import 'package:movietracker_core/src/database/database.dart';
import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/media_item.dart';
import 'package:movietracker_core/src/tag.dart';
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
  /// also stands for its viewings and tags.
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

  /// Gives the media item the tag [name], which is created if there is none.
  /// Returns false if the media item already has it.
  Future<bool> addTag(String mediaId, String name) async {
    final tag = await _database.findTagNamed(name) ?? await _createTag(name);
    final before = await _database.findMediaTag(mediaId, tag.id);
    if (before != null && before.deletedAt == null) return false;
    final after = MediaTagRow(
      mediaId: mediaId,
      tagId: tag.id,
      createdAt: now,
      updatedAt: now,
    );
    await _database.saveMediaTag(after);
    steps.add((database, now) => database.saveMediaTag(_deleted(after, now)));
    return true;
  }

  /// Returns false if the media item does not have the tag.
  Future<bool> removeTag(String mediaId, String tagId) async {
    final before = await _database.findMediaTag(mediaId, tagId);
    if (before == null || before.deletedAt != null) return false;
    await _database.saveMediaTag(_deleted(before, now));
    steps.add(
      (database, now) => database.saveMediaTag(before.copyWith(updatedAt: now)),
    );
    return true;
  }

  Future<Tag> _createTag(String name) async {
    final tag = Tag(id: newUuid(), name: name, createdAt: now, updatedAt: now);
    await _database.saveTag(tag);
    steps.add((database, now) => database.saveTag(tag.deleted(now)));
    return tag;
  }
}

MediaTagRow _deleted(MediaTagRow row, DateTime now) =>
    row.copyWith(updatedAt: now, deletedAt: Value(now));
