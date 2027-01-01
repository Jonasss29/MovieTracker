import 'package:drift/drift.dart';
import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/database/tables.dart';
import 'package:movietracker_core/src/media_item.dart';
import 'package:movietracker_core/src/media_status.dart';
import 'package:movietracker_core/src/media_type.dart';
import 'package:movietracker_core/src/viewing.dart';

part 'generated/database.g.dart';

@DriftDatabase(
  tables: [MediaItems, Viewings, Tags, MediaTags, RemovedRecords, Settings],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// Stays at 1 until the first release (PLAN.md §8).
  static const currentVersion = 1;

  @override
  int get schemaVersion => currentVersion;

  Future<void> saveSetting(String key, String value) => into(settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  /// All that have not been deleted, the newest first.
  Future<List<MediaItem>> allItems() =>
      (select(mediaItems)
            ..where((row) => row.deletedAt.isNull())
            ..orderBy([
              (row) => OrderingTerm.desc(row.createdAt),
              (row) => OrderingTerm(expression: row.id),
            ]))
          .get();

  /// Null if it has been deleted, just as if it had never existed.
  Future<MediaItem?> findItem(String id) =>
      (select(mediaItems)
            ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
          .getSingleOrNull();

  /// Oldest first. The ones without a day come before all others.
  Future<List<Viewing>> viewingsOf(String mediaId) =>
      (select(viewings)
            ..where((row) => row.mediaId.equals(mediaId))
            ..where((row) => row.deletedAt.isNull())
            ..orderBy([
              (row) => OrderingTerm(expression: row.completedOn),
              (row) => OrderingTerm(expression: row.createdAt),
            ]))
          .get();

  /// Null if it has been deleted, just as if it had never existed.
  Future<Viewing?> findViewing(String id) =>
      (select(viewings)
            ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
          .getSingleOrNull();

  Future<void> saveItem(MediaItem item) =>
      into(mediaItems).insertOnConflictUpdate(
        // Every field has to be listed, even if it is null. Otherwise the old
        // value stays.
        MediaItemsCompanion(
          id: Value(item.id),
          type: Value(item.type),
          title: Value(item.title),
          year: Value(item.year),
          status: Value(item.status),
          statusChangedAt: Value(item.statusChangedAt),
          season: Value(item.season),
          episode: Value(item.episode),
          positionSeconds: Value(item.positionSeconds),
          ratingTenths: Value(item.ratingTenths),
          favorite: Value(item.favorite),
          note: Value(item.note),
          details: Value(item.details),
          link: Value(item.link),
          lastWatchedOn: Value(item.lastWatchedOn),
          releaseDate: Value(item.releaseDate),
          releaseHintHidden: Value(item.releaseHintHidden),
          createdAt: Value(item.createdAt),
          updatedAt: Value(item.updatedAt),
          deletedAt: Value(item.deletedAt),
        ),
      );

  Future<void> saveViewing(Viewing viewing) =>
      into(viewings).insertOnConflictUpdate(
        ViewingsCompanion(
          id: Value(viewing.id),
          mediaId: Value(viewing.mediaId),
          completedOn: Value(viewing.completedOn),
          createdAt: Value(viewing.createdAt),
          updatedAt: Value(viewing.updatedAt),
          deletedAt: Value(viewing.deletedAt),
        ),
      );
}
