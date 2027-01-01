import 'dart:io';

import 'package:movietracker_core/movietracker_core.dart';
import 'package:movietracker_core/src/encryption/bootstrap.dart' show KdfCost;
import 'package:test/test.dart';

/// The least that Argon2id allows, so that tests do not wait for it.
const cheap = KdfCost(memoryKiB: 8, passes: 1);

/// A library in a temporary folder with a clock that only moves on request.
class LibraryFixture {
  LibraryFixture._(this._temp, this.folder);

  static Future<LibraryFixture> create({Protection? protection}) async {
    final temp = Directory.systemTemp.createTempSync('movietracker-test-');
    final fixture = LibraryFixture._(temp, DataFolder.open(temp.path));
    addTearDown(fixture._delete);
    await MediaLibrary.create(fixture.folder, protection: protection);
    await fixture.reopen(protection?.password);
    return fixture;
  }

  final Directory _temp;
  final DataFolder folder;
  MediaLibrary? _library;

  /// In the evening, so that a wrong time zone would change the day.
  DateTime now = DateTime(2026, 12, 29, 23, 30);

  MediaLibrary get library => _library!;

  Day get today => Day.of(now);

  String path(String name) => '${_temp.path}${Platform.pathSeparator}$name';

  Future<void> reopen([Secret? secret]) async {
    await _library?.close();
    _library = await MediaLibrary.open(
      folder,
      appVersion: '0.1.0',
      secret: secret,
      now: () => now,
    );
  }

  /// Creates a media item and returns it as it was saved.
  Future<MediaItem> add({
    String title = 'Salt Border',
    MediaType type = MediaType.movie,
    MediaStatus status = MediaStatus.watchlist,
    int? year,
    int? season,
    int? episode,
    int? positionSeconds,
    int? ratingTenths,
    bool favorite = false,
    String? note,
    String? details,
    String? link,
    ReleaseDate? releaseDate,
    Day? completedOn,
    List<String> tags = const [],
  }) async => item(
    await library.createItem(
      NewItem(
        title: title,
        type: type,
        status: status,
        year: year,
        season: season,
        episode: episode,
        positionSeconds: positionSeconds,
        ratingTenths: ratingTenths,
        favorite: favorite,
        note: note,
        details: details,
        link: link,
        releaseDate: releaseDate,
        completedOn: completedOn,
        tags: tags,
      ),
    ),
  );

  Future<MediaItem> item(String id) async => (await library.item(id))!;

  Future<List<Day?>> viewingDays(String id) async => [
    for (final viewing in await library.viewings(id)) viewing.completedOn,
  ];

  Future<List<String>> tagNames(String id) async => [
    for (final tag in await library.tags(id)) tag.name,
  ];

  void wait(Duration duration) => now = now.add(duration);

  Future<void> _delete() async {
    await _library?.close();
    folder.close();
    _temp.deleteSync(recursive: true);
  }
}

/// Matches an [InvalidItemException] for exactly these fields.
Matcher throwsInvalid(Map<ItemField, InvalidReason> fields) => throwsA(
  isA<InvalidItemException>().having(
    (error) => {for (final (:field, :reason) in error.fields) field: reason},
    'fields',
    fields,
  ),
);
