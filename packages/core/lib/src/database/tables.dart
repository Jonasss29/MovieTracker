import 'package:drift/drift.dart';
import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/media_item.dart';
import 'package:movietracker_core/src/media_status.dart';
import 'package:movietracker_core/src/media_type.dart';
import 'package:movietracker_core/src/tag.dart';
import 'package:movietracker_core/src/viewing.dart';

// SPEC.md §2 describes the fields. What values are allowed is checked before
// anything is written, see `item_rules.dart`.

mixin _Times on Table {
  IntColumn get createdAt => integer().map(const MomentConverter())();
  IntColumn get updatedAt => integer().map(const MomentConverter())();
  IntColumn get deletedAt =>
      integer().map(const MomentConverter()).nullable()();

  @override
  bool get isStrict => true;
}

@UseRowClass(MediaItem)
class MediaItems extends Table with _Times {
  TextColumn get id => text()();
  TextColumn get type => text().map(const MediaTypeConverter())();
  TextColumn get title => text()();
  IntColumn get year => integer().nullable()();
  TextColumn get status => text().map(const MediaStatusConverter())();
  IntColumn get statusChangedAt => integer().map(const MomentConverter())();
  IntColumn get season => integer().nullable()();
  IntColumn get episode => integer().nullable()();
  IntColumn get positionSeconds => integer().nullable()();
  IntColumn get ratingTenths => integer().nullable()();
  BoolColumn get favorite => boolean()();
  TextColumn get note => text().nullable()();
  TextColumn get details => text().nullable()();
  TextColumn get link => text().nullable()();
  TextColumn get lastWatchedOn => text().map(const DayConverter()).nullable()();
  TextColumn get releaseDate =>
      text().map(const ReleaseDateConverter()).nullable()();
  BoolColumn get releaseHintHidden => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

@UseRowClass(Viewing)
@TableIndex(name: 'viewings_media', columns: {#mediaId})
class Viewings extends Table with _Times {
  TextColumn get id => text()();
  TextColumn get mediaId => text().references(MediaItems, #id)();
  TextColumn get completedOn => text().map(const DayConverter()).nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@UseRowClass(Tag)
class Tags extends Table with _Times {
  TextColumn get id => text()();
  TextColumn get name => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('MediaTagRow')
@TableIndex(name: 'media_tags_tag', columns: {#tagId})
class MediaTags extends Table with _Times {
  TextColumn get mediaId => text().references(MediaItems, #id)();
  TextColumn get tagId => text().references(Tags, #id)();

  @override
  Set<Column> get primaryKey => {mediaId, tagId};
}

/// What is left of data the user has removed for good (SPEC.md §2.7).
@DataClassName('RemovedRecordRow')
class RemovedRecords extends Table {
  /// The table the record was in.
  TextColumn get kind => text()();
  TextColumn get id => text()();
  IntColumn get deletedAt => integer().map(const MomentConverter())();

  @override
  Set<Column> get primaryKey => {kind, id};

  @override
  bool get isStrict => true;
}

/// Never change this table: an older app has to find [SettingKey.writtenBy] in
/// a database it cannot read otherwise.
@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};

  @override
  bool get isStrict => true;
}

/// Keys in [Settings] that the core uses itself. The others are in `Setting`
/// (SPEC.md §9).
abstract final class SettingKey {
  static const deviceId = 'device_id';

  /// Version of the app that has written last.
  static const writtenBy = 'written_by';

  /// Which backups still have to be deleted, see `BackupCleanup`.
  static const backupCleanup = 'backup_cleanup';
}

/// Moments are milliseconds since 1970 in UTC.
class MomentConverter extends TypeConverter<DateTime, int> {
  const MomentConverter();

  @override
  DateTime fromSql(int fromDb) =>
      DateTime.fromMillisecondsSinceEpoch(fromDb, isUtc: true);

  @override
  int toSql(DateTime value) => value.millisecondsSinceEpoch;
}

class DayConverter extends TypeConverter<Day, String> {
  const DayConverter();

  @override
  Day fromSql(String fromDb) => Day.tryParse(fromDb)!;

  @override
  String toSql(Day value) => '$value';
}

class ReleaseDateConverter extends TypeConverter<ReleaseDate, String> {
  const ReleaseDateConverter();

  @override
  ReleaseDate fromSql(String fromDb) => ReleaseDate.tryParse(fromDb)!;

  @override
  String toSql(ReleaseDate value) => '$value';
}

class MediaTypeConverter extends TypeConverter<MediaType, String> {
  const MediaTypeConverter();

  @override
  MediaType fromSql(String fromDb) =>
      MediaType.values.singleWhere((type) => type.code == fromDb);

  @override
  String toSql(MediaType value) => value.code;
}

class MediaStatusConverter extends TypeConverter<MediaStatus, String> {
  const MediaStatusConverter();

  @override
  MediaStatus fromSql(String fromDb) =>
      MediaStatus.values.singleWhere((status) => status.code == fromDb);

  @override
  String toSql(MediaStatus value) => value.code;
}
