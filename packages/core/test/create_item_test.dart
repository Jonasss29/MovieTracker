import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

import 'library_fixture.dart';

void main() {
  late LibraryFixture fixture;

  setUp(() async => fixture = await LibraryFixture.create());

  test('a title is enough', () async {
    final item = await fixture.add(title: 'Salt Border');

    expect(item.title, 'Salt Border');
    expect(item.type, MediaType.movie);
    expect(item.status, MediaStatus.watchlist);
    expect([
      item.year,
      item.season,
      item.episode,
      item.positionSeconds,
      item.ratingTenths,
      item.note,
      item.details,
      item.link,
      item.lastWatchedOn,
      item.releaseDate,
      item.deletedAt,
    ], everyElement(isNull));
    expect(item.favorite, isFalse);
    expect(item.createdAt, fixture.now.toUtc());
    expect(item.updatedAt, fixture.now.toUtc());
    expect(item.statusChangedAt, fixture.now.toUtc());
  });

  test('everything is still there after a restart', () async {
    final before = await fixture.add(
      title: 'Größe & 100 % 映画 🎬',
      type: MediaType.series,
      status: MediaStatus.dropped,
      year: 1987,
      season: 4,
      episode: 6,
      positionSeconds: 5025,
      ratingTenths: 0,
      favorite: true,
      note: 'Only the first half',
      details: 'One line\n\n  and another',
      link: 'https://example.com/watch?v=1&t=2#top',
    );

    await fixture.reopen();

    final after = await fixture.item(before.id);
    expect(after == before, isTrue);
    expect(after.season, 4);
    expect(after.episode, 6);
    expect(after.positionSeconds, 5025);
    expect(after.ratingTenths, 0);
    expect(after.lastWatchedOn, fixture.today);
    expect(after.details, 'One line\n\n  and another');
  });

  test('texts are tidied up and blank ones count as empty', () async {
    final item = await fixture.add(
      title: '  Salt \n  Border ',
      note: ' one\r\n two ',
      details: ' \n ',
      link: ' https://example.com ',
    );

    expect(item.title, 'Salt Border');
    expect(item.note, 'one two');
    expect(item.details, isNull);
    expect(item.link, 'https://example.com');
  });

  test('only keeps what exists for the status and the type', () async {
    Future<MediaItem> add(MediaType type, MediaStatus status) => fixture.add(
      type: type,
      status: status,
      season: 2,
      episode: 3,
      positionSeconds: 60,
      ratingTenths: 85,
      releaseDate: ReleaseDate(2027, 3),
      completedOn: Day(2026, 5, 1),
    );
    List<Object?> fields(MediaItem item) => [
      item.season,
      item.episode,
      item.positionSeconds,
      item.ratingTenths,
      item.releaseDate,
      item.lastWatchedOn,
    ];
    final release = ReleaseDate(2027, 3);
    final today = fixture.today;

    for (final (type, status, expected) in [
      (
        MediaType.series,
        MediaStatus.watchlist,
        [null, null, null, null, release, null],
      ),
      (MediaType.series, MediaStatus.watching, [2, 3, 60, null, null, today]),
      (MediaType.series, MediaStatus.paused, [2, 3, 60, null, null, today]),
      (
        MediaType.series,
        MediaStatus.awaitingEpisodes,
        [2, 3, null, 85, release, null],
      ),
      (MediaType.series, MediaStatus.dropped, [2, 3, 60, 85, null, today]),
      (
        MediaType.series,
        MediaStatus.watched,
        [null, null, null, 85, null, Day(2026, 5, 1)],
      ),
      (
        MediaType.movie,
        MediaStatus.watching,
        [null, null, 60, null, null, today],
      ),
    ]) {
      expect(fields(await add(type, status)), expected, reason: '$status');
    }
  });

  test('a series that is being watched starts at the beginning', () async {
    final item = await fixture.add(
      type: MediaType.series,
      status: MediaStatus.watching,
    );

    expect((item.season, item.episode), (1, 1));
  });

  test('something watched gets a viewing, with or without a day', () async {
    final known = await fixture.add(
      status: MediaStatus.watched,
      completedOn: Day(2026, 5, 1),
    );
    final unknown = await fixture.add(status: MediaStatus.watched);
    final planned = await fixture.add();

    expect(await fixture.viewingDays(known.id), [Day(2026, 5, 1)]);
    expect(await fixture.viewingDays(unknown.id), [null]);
    expect(unknown.lastWatchedOn, isNull);
    expect(await fixture.viewingDays(planned.id), isEmpty);
  });

  test('the year comes from the title if it is empty', () async {
    final item = await fixture.add(title: 'Salt Border (1987)');
    expect((item.title, item.year), ('Salt Border', 1987));

    final same = await fixture.add(title: 'Salt Border (1987)', year: 1987);
    expect((same.title, same.year), ('Salt Border', 1987));

    final other = await fixture.add(title: 'Salt Border (1987)', year: 2020);
    expect((other.title, other.year), ('Salt Border (1987)', 2020));

    final bare = await fixture.add(title: 'Salt Border 1987');
    expect((bare.title, bare.year), ('Salt Border 1987', null));
  });

  test('the year comes from the release date if it is empty', () async {
    final date = ReleaseDate(2027, 3);

    expect((await fixture.add(releaseDate: date)).year, 2027);
    expect((await fixture.add(releaseDate: date, year: 2026)).year, 2026);
    final waiting = await fixture.add(
      type: MediaType.series,
      status: MediaStatus.awaitingEpisodes,
      releaseDate: date,
    );
    expect(waiting.year, isNull);
  });

  test('there is no hint for something that was already out', () async {
    final past = await fixture.add(releaseDate: ReleaseDate(2026, 11));
    final future = await fixture.add(releaseDate: ReleaseDate(2026, 12));

    expect(past.releaseHintHidden, isTrue);
    expect(future.releaseHintHidden, isFalse);
  });

  test('a season or an episode alone brings the other one along', () async {
    Future<(int?, int?)> add({int? season, int? episode}) async {
      final MediaItem(season: newSeason, episode: newEpisode) = await fixture
          .add(
            type: MediaType.series,
            status: MediaStatus.paused,
            season: season,
            episode: episode,
          );
      return (newSeason, newEpisode);
    }

    expect(await add(season: 3), (3, 1));
    expect(await add(episode: 5), (1, 5));
    expect(await add(), (null, null));
  });

  test('can be checked without saving', () {
    List<InvalidField> check(String title, {int? year, int? rating}) =>
        validateNewItem(
          NewItem(
            title: title,
            type: MediaType.movie,
            status: MediaStatus.watched,
            year: year,
            ratingTenths: rating,
          ),
          today: fixture.today,
        );

    expect(check('Salt Border'), isEmpty);
    expect(check(' ', year: 1700, rating: 110), [
      (field: ItemField.title, reason: InvalidReason.missing),
      (field: ItemField.year, reason: InvalidReason.outOfRange),
      (field: ItemField.rating, reason: InvalidReason.outOfRange),
    ]);
  });

  group('refuses', () {
    void refuses(
      String what,
      Map<ItemField, InvalidReason> fields,
      Future<void> Function() add,
    ) => test(what, () => expect(add(), throwsInvalid(fields)));

    refuses('a blank title', {
      ItemField.title: InvalidReason.missing,
    }, () => fixture.add(title: ' \n '));
    refuses(
      'texts that are too long, all at once',
      {
        ItemField.title: InvalidReason.tooLong,
        ItemField.note: InvalidReason.tooLong,
        ItemField.details: InvalidReason.tooLong,
        ItemField.link: InvalidReason.tooLong,
      },
      () => fixture.add(
        title: 'x' * 301,
        note: 'x' * 501,
        details: 'x' * 20001,
        link: 'https://example.com/${'x' * 4077}',
      ),
    );
    refuses('a year before the first movies', {
      ItemField.year: InvalidReason.outOfRange,
    }, () => fixture.add(year: 1879));
    refuses('a year too far ahead', {
      ItemField.year: InvalidReason.outOfRange,
    }, () => fixture.add(year: 2037));
    refuses('a release date too far ahead', {
      ItemField.year: InvalidReason.outOfRange,
      ItemField.releaseDate: InvalidReason.outOfRange,
    }, () => fixture.add(releaseDate: ReleaseDate(2037, 1)));
    refuses('a movie that waits for episodes', {
      ItemField.status: InvalidReason.notApplicable,
    }, () => fixture.add(status: MediaStatus.awaitingEpisodes));
    refuses(
      'numbers out of range',
      {
        ItemField.season: InvalidReason.outOfRange,
        ItemField.episode: InvalidReason.outOfRange,
        ItemField.position: InvalidReason.outOfRange,
        ItemField.rating: InvalidReason.outOfRange,
      },
      () => fixture.add(
        type: MediaType.series,
        status: MediaStatus.dropped,
        season: 0,
        episode: 10000,
        positionSeconds: 360000,
        ratingTenths: 101,
      ),
    );
    refuses(
      'a viewing in the future',
      {ItemField.completedOn: InvalidReason.inFuture},
      () => fixture.add(
        status: MediaStatus.watched,
        completedOn: Day(2026, 12, 30),
      ),
    );
    refuses(
      'a viewing before there were films',
      {ItemField.completedOn: InvalidReason.outOfRange},
      () => fixture.add(
        status: MediaStatus.watched,
        completedOn: Day(1879, 12, 31),
      ),
    );
    for (final link in [
      'stream.example',
      'javascript:alert(1)',
      'file:///C:/film.mkv',
      'https://',
      'https://example.com/\u0007',
    ]) {
      test('${Uri.encodeFull(link)} is no link', () {
        expect(isLink(link), isFalse);
      });
      refuses('the link ${Uri.encodeFull(link)}', {
        ItemField.link: InvalidReason.noLink,
      }, () => fixture.add(link: link));
    }
  });

  test('accepts the largest values', () async {
    final item = await fixture.add(
      // Every emoji is one character for the user.
      title: '🎬' * 300,
      type: MediaType.series,
      status: MediaStatus.dropped,
      year: 2036,
      season: 9999,
      episode: 9999,
      positionSeconds: 359999,
      ratingTenths: 100,
      note: 'x' * 500,
      details: 'x' * 20000,
      link: 'https://example.com/${'x' * 4076}',
    );

    expect(item.title.runes, hasLength(300));
    expect(item.link, hasLength(4096));
  });

  test('saves nothing if a value is refused', () async {
    await expectLater(
      fixture.add(title: '', status: MediaStatus.watched),
      throwsA(isA<InvalidItemException>()),
    );

    expect(await fixture.library.undo(), isFalse);
  });
}
