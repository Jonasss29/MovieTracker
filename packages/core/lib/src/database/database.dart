import 'package:drift/drift.dart';
import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/database/tables.dart';
import 'package:movietracker_core/src/media_item.dart';
import 'package:movietracker_core/src/media_status.dart';
import 'package:movietracker_core/src/media_type.dart';
import 'package:movietracker_core/src/tag.dart';
import 'package:movietracker_core/src/tagged_item.dart';
import 'package:movietracker_core/src/text_key.dart';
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

  /// Null if it has never been saved.
  Future<String?> findSetting(String key) async => (await (select(
    settings,
  )..where((row) => row.key.equals(key))).getSingleOrNull())?.value;

  Future<void> saveSetting(String key, String value) => into(settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Future<void> removeSetting(String key) =>
      (delete(settings)..where((row) => row.key.equals(key))).go();

  /// All that have not been deleted, the newest first.
  Future<List<TaggedItem>> allTaggedItems() async {
    // Reading every tag only once is much faster than a join.
    final names = {
      for (final tag in await (select(
        tags,
      )..where((row) => row.deletedAt.isNull())).get())
        tag.id: tag,
    };
    final links = <String, List<(DateTime, Tag)>>{};
    for (final link in await (select(
      mediaTags,
    )..where((row) => row.deletedAt.isNull())).get()) {
      if (names[link.tagId] case final tag?) {
        (links[link.mediaId] ??= []).add((link.createdAt, tag));
      }
    }
    final watched = <String, List<Viewing>>{};
    for (final viewing in await _viewings().get()) {
      (watched[viewing.mediaId] ??= []).add(viewing);
    }
    return [
      for (final item in await _allItems())
        TaggedItem(
          item,
          tags: _firstAddedFirst(links[item.id] ?? const []),
          viewings: watched[item.id] ?? const [],
        ),
    ];
  }

  /// Null if it has been deleted, just as if it had never existed.
  Future<TaggedItem?> findTaggedItem(String id) async {
    final item = await findItem(id);
    return item == null
        ? null
        : TaggedItem(
            item,
            tags: await tagsOf(id),
            viewings: await viewingsOf(id),
          );
  }

  Future<List<MediaItem>> _allItems() =>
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
      (_viewings()..where((row) => row.mediaId.equals(mediaId))).get();

  /// The ones of all media items, in the order of [viewingsOf].
  SimpleSelectStatement<$ViewingsTable, Viewing> _viewings() => select(viewings)
    ..where((row) => row.deletedAt.isNull())
    ..orderBy([
      (row) => OrderingTerm(expression: row.completedOn),
      (row) => OrderingTerm(expression: row.createdAt),
    ]);

  /// Null if it has been deleted, just as if it had never existed.
  Future<Viewing?> findViewing(String id) =>
      (select(viewings)
            ..where((row) => row.id.equals(id) & row.deletedAt.isNull()))
          .getSingleOrNull();

  /// The tags of one media item, the first one added comes first.
  Future<List<Tag>> tagsOf(String mediaId) async {
    final query =
        select(tags)
            .join([innerJoin(mediaTags, mediaTags.tagId.equalsExp(tags.id))])
          ..where(mediaTags.mediaId.equals(mediaId))
          ..where(mediaTags.deletedAt.isNull() & tags.deletedAt.isNull());
    return _firstAddedFirst([
      for (final row in await query.get())
        (row.readTable(mediaTags).createdAt, row.readTable(tags)),
    ]);
  }

  /// The case does not matter.
  Future<Tag?> findTagNamed(String name) async {
    // SQLite only knows the case of the letters from A to Z.
    final wanted = name.toLowerCase();
    final all = await (select(
      tags,
    )..where((row) => row.deletedAt.isNull())).get();
    return all.where((tag) => tag.name.toLowerCase() == wanted).firstOrNull;
  }

  /// Also finds what has been deleted, because there can only be one.
  Future<MediaTagRow?> findMediaTag(String mediaId, String tagId) =>
      (select(mediaTags)..where(
            (row) => row.mediaId.equals(mediaId) & row.tagId.equals(tagId),
          ))
          .getSingleOrNull();

  Future<void> saveTag(Tag tag) => into(tags).insertOnConflictUpdate(
    TagsCompanion(
      id: Value(tag.id),
      name: Value(tag.name),
      createdAt: Value(tag.createdAt),
      updatedAt: Value(tag.updatedAt),
      deletedAt: Value(tag.deletedAt),
    ),
  );

  Future<void> saveMediaTag(MediaTagRow row) =>
      into(mediaTags).insertOnConflictUpdate(row.toCompanion(false));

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

/// Those added together come from A to Z.
List<Tag> _firstAddedFirst(List<(DateTime, Tag)> links) {
  final sorted =
      [for (final (added, tag) in links) (added, textKey(tag.name), tag)]
        ..sort((a, b) {
          final times = a.$1.compareTo(b.$1);
          return times != 0 ? times : a.$2.compareTo(b.$2);
        });
  return [for (final (_, _, tag) in sorted) tag];
}
