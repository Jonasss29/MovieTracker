import 'dart:io';

import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

import 'library_fixture.dart';

void main() {
  late LibraryFixture fixture;
  late MediaLibrary library;

  setUp(() async {
    fixture = await LibraryFixture.create();
    library = fixture.library;
  });

  /// Changes something a day later and returns the result.
  Future<MediaItem> update(MediaItem item, ItemEdit edit) async {
    fixture.wait(const Duration(days: 1));
    await library.updateItem(item.id, edit);
    return fixture.item(item.id);
  }

  Future<MediaItem> move(MediaItem item, MediaStatus status) async {
    fixture.wait(const Duration(days: 1));
    await library.setStatus(item.id, status);
    return fixture.item(item.id);
  }

  Future<MediaItem> watching({MediaType type = MediaType.series}) =>
      fixture.add(
        type: type,
        status: MediaStatus.watching,
        season: 2,
        episode: 5,
        positionSeconds: 60,
      );

  group('fields', () {
    test('change one by one, the others stay', () async {
      final before = await fixture.add(year: 1987, note: 'old', favorite: true);

      final after = await update(before, ItemEdit(note: () => 'new'));

      expect(
        after,
        before.copyWith(note: () => 'new', updatedAt: fixture.now.toUtc()),
      );
      expect(after.statusChangedAt, before.createdAt);
    });

    test('can be cleared', () async {
      final before = await fixture.add(
        year: 1987,
        note: 'note',
        details: 'details',
        link: 'https://example.com',
      );

      final after = await update(
        before,
        ItemEdit(
          year: () => null,
          note: () => ' ',
          details: () => '',
          link: () => null,
        ),
      );

      expect([
        after.year,
        after.note,
        after.details,
        after.link,
      ], everyElement(isNull));
    });

    test('that stay the same are no change', () async {
      final before = await fixture.add(title: 'Salt Border', year: 1987);
      fixture.wait(const Duration(days: 1));

      final changed = await library.updateItem(
        before.id,
        ItemEdit(title: ' Salt  Border ', year: () => 1987),
      );

      expect(changed, isFalse);
      expect(await fixture.item(before.id), before);
    });

    test('take the year from the title if there is no other one', () async {
      final item = await fixture.add();
      const edit = ItemEdit(title: 'Night Ferry (1987)');

      var after = await update(item, edit);
      expect((after.title, after.year), ('Night Ferry', 1987));

      after = await update(after, ItemEdit(year: () => 2020));
      after = await update(after, edit);
      expect((after.title, after.year), ('Night Ferry (1987)', 2020));

      after = await update(
        after,
        ItemEdit(title: edit.title, year: () => null),
      );
      expect((after.title, after.year), ('Night Ferry', 1987));
    });

    test('are refused with the reason, and nothing is saved', () async {
      final before = await fixture.add(year: 1987);

      await expectLater(
        library.updateItem(
          before.id,
          ItemEdit(title: '', year: () => 87, note: () => 'new'),
        ),
        throwsInvalid({
          ItemField.title: InvalidReason.missing,
          ItemField.year: InvalidReason.outOfRange,
        }),
      );

      expect(await fixture.item(before.id), before);
    });

    test('do not matter to each other after the clock was set back', () async {
      final item = await watching();
      fixture.now = DateTime(2020);

      final after = await update(item, const ItemEdit(title: 'Other'));

      expect(after.title, 'Other');
      expect(after.lastWatchedOn, Day(2026, 12, 29));
      await expectLater(
        library.updateItem(
          item.id,
          ItemEdit(lastWatchedOn: () => Day(2026, 12, 28)),
        ),
        throwsInvalid({ItemField.lastWatchedOn: InvalidReason.inFuture}),
      );
    });
  });

  group('release date', () {
    test('takes the year along until the user enters another one', () async {
      var item = await fixture.add();
      item = await update(
        item,
        ItemEdit(releaseDate: () => ReleaseDate(2027, 3)),
      );
      expect(item.year, 2027);
      item = await update(
        item,
        ItemEdit(releaseDate: () => ReleaseDate(2028, 1, 14)),
      );
      expect(item.year, 2028);

      item = await update(item, ItemEdit(year: () => 2027));
      item = await update(
        item,
        ItemEdit(releaseDate: () => ReleaseDate(2029, 1)),
      );
      expect(item.year, 2027);
    });

    test('shows the hint again when it is moved', () async {
      var item = await fixture.add(releaseDate: ReleaseDate(2026, 12, 30));
      item = await update(item, const ItemEdit(releaseHintHidden: true));
      expect(item.releaseHintHidden, isTrue);

      item = await update(
        item,
        ItemEdit(releaseDate: () => ReleaseDate(2027, 3)),
      );

      expect(item.releaseHintHidden, isFalse);
    });

    test('is only for what the user is waiting for', () async {
      final item = await watching();

      await expectLater(
        library.updateItem(
          item.id,
          ItemEdit(releaseDate: () => ReleaseDate(2027, 3)),
        ),
        throwsInvalid({ItemField.releaseDate: InvalidReason.notApplicable}),
      );
    });
  });

  group('type', () {
    test('a movie has no episodes', () async {
      final item = await update(
        await watching(),
        const ItemEdit(type: MediaType.movie),
      );

      expect(item.type, MediaType.movie);
      expect([
        item.season,
        item.episode,
        item.positionSeconds,
      ], everyElement(isNull));
      expect(item.status, MediaStatus.watching);
    });

    test('a movie cannot wait for episodes', () async {
      final before = await fixture.add(
        type: MediaType.series,
        status: MediaStatus.awaitingEpisodes,
        releaseDate: ReleaseDate(2027, 3),
      );

      final item = await update(before, const ItemEdit(type: MediaType.movie));

      expect(item.status, MediaStatus.watching);
      expect(item.statusChangedAt, fixture.now.toUtc());
      expect(item.lastWatchedOn, fixture.today);
      expect(item.releaseDate, isNull);
    });

    test('a series that is being watched starts at the beginning', () async {
      final item = await update(
        await watching(type: MediaType.movie),
        const ItemEdit(type: MediaType.series),
      );

      expect((item.season, item.episode), (1, 1));
      expect(item.positionSeconds, isNull);
    });
  });

  group('status', () {
    test('watching starts a series and ends the waiting', () async {
      final item = await move(
        await fixture.add(
          type: MediaType.series,
          releaseDate: ReleaseDate(2027, 3),
        ),
        MediaStatus.watching,
      );

      expect(item.status, MediaStatus.watching);
      expect(item.statusChangedAt, fixture.now.toUtc());
      expect(item.updatedAt, fixture.now.toUtc());
      expect((item.season, item.episode), (1, 1));
      expect(item.lastWatchedOn, fixture.today);
      expect(item.releaseDate, isNull);
    });

    test('watching goes on where the user has stopped', () async {
      final item = await move(
        await fixture.add(
          type: MediaType.series,
          status: MediaStatus.paused,
          season: 2,
          episode: 5,
          positionSeconds: 60,
        ),
        MediaStatus.watching,
      );

      expect((item.season, item.episode, item.positionSeconds), (2, 5, 60));
    });

    for (final status in [
      MediaStatus.watchlist,
      MediaStatus.paused,
      MediaStatus.dropped,
    ]) {
      test('${status.code} keeps episode, position and day', () async {
        final item = await move(await watching(), status);

        expect((item.season, item.episode, item.positionSeconds), (2, 5, 60));
        expect(item.lastWatchedOn, Day(2026, 12, 29));
      });
    }

    for (final status in [MediaStatus.paused, MediaStatus.dropped]) {
      test('${status.code} clears the release date', () async {
        final item = await move(
          await fixture.add(releaseDate: ReleaseDate(2026, 11)),
          status,
        );

        expect(item.releaseDate, isNull);
        expect(item.releaseHintHidden, isFalse);
      });
    }

    test('awaiting_episodes clears only the position', () async {
      final item = await move(await watching(), MediaStatus.awaitingEpisodes);

      expect((item.season, item.episode, item.positionSeconds), (2, 5, null));
    });

    test('watched adds a viewing from today', () async {
      final item = await move(await watching(), MediaStatus.watched);

      expect(item.positionSeconds, isNull);
      expect(item.lastWatchedOn, fixture.today);
      expect(await fixture.viewingDays(item.id), [fixture.today]);
    });

    test('viewings stay when something is watched again', () async {
      var item = await fixture.add(
        status: MediaStatus.watched,
        completedOn: Day(2020, 1, 1),
      );
      item = await move(item, MediaStatus.watching);
      expect(await fixture.viewingDays(item.id), [Day(2020, 1, 1)]);

      item = await move(item, MediaStatus.watched);

      expect(await fixture.viewingDays(item.id), [
        Day(2020, 1, 1),
        fixture.today,
      ]);
    });

    test('the day of something watched follows from the viewings', () async {
      final item = await fixture.add(status: MediaStatus.watched);

      await expectLater(
        library.updateItem(
          item.id,
          ItemEdit(lastWatchedOn: () => Day(2026, 1, 1)),
        ),
        throwsInvalid({ItemField.lastWatchedOn: InvalidReason.notApplicable}),
      );
    });

    test('that stays the same is no change', () async {
      final item = await fixture.add(status: MediaStatus.watched);
      fixture.wait(const Duration(days: 1));

      expect(await library.setStatus(item.id, MediaStatus.watched), isNull);
      expect(await fixture.item(item.id), item);
      expect(await fixture.viewingDays(item.id), hasLength(1));
    });

    test('is refused if it does not exist for the type', () async {
      final item = await fixture.add();

      await expectLater(
        library.setStatus(item.id, MediaStatus.awaitingEpisodes),
        throwsInvalid({ItemField.status: InvalidReason.notApplicable}),
      );
    });
  });

  group('undo', () {
    test('restores what was there, with a new time', () async {
      final before = await watching();
      await move(before, MediaStatus.watched);
      fixture.wait(const Duration(hours: 1));

      expect(await library.undo(), isTrue);

      expect(
        await fixture.item(before.id),
        before.copyWith(updatedAt: fixture.now.toUtc()),
      );
      expect(await fixture.viewingDays(before.id), isEmpty);
    });

    test('brings back what was deleted', () async {
      final before = await fixture.add();
      await library.deleteItem(before.id);
      expect(await library.item(before.id), isNull);

      await library.undo();

      expect((await fixture.item(before.id)).title, before.title);
    });

    test('removes what was created', () async {
      final item = await fixture.add(status: MediaStatus.watched);

      await library.undo();

      expect(await library.item(item.id), isNull);
      expect(await library.viewings(item.id), isEmpty);
    });

    test('goes back step by step, at most 200 times', () async {
      final item = await fixture.add(title: '0');
      for (var i = 1; i <= 201; i++) {
        await library.updateItem(item.id, ItemEdit(title: '$i'));
      }

      expect(await library.undo(), isTrue);
      expect((await fixture.item(item.id)).title, '200');
      var undone = 1;
      while (await library.undo()) {
        undone++;
      }

      expect(undone, 200);
      expect((await fixture.item(item.id)).title, '1');
    });

    test('keeps the order of changes that are made at once', () async {
      final item = await fixture.add(title: '0');

      await Future.wait([
        library.updateItem(item.id, const ItemEdit(title: '1')),
        library.updateItem(item.id, const ItemEdit(title: '2')),
        library.undo(),
      ]);

      expect((await fixture.item(item.id)).title, '1');
    });

    test('forgets everything when the library is closed', () async {
      await fixture.add();
      await fixture.reopen();

      expect(await fixture.library.undo(), isFalse);
    });
  });

  test('unknown and deleted media items cannot be changed', () async {
    final item = await fixture.add();
    await library.deleteItem(item.id);

    for (final id in [item.id, 'unknown']) {
      await expectLater(library.deleteItem(id), throwsStateError);
      await expectLater(
        library.updateItem(id, const ItemEdit(title: 'x')),
        throwsStateError,
      );
      await expectLater(
        library.setStatus(id, MediaStatus.paused),
        throwsStateError,
      );
    }
  });

  test('a change that cannot be saved leaves no trace', () async {
    final item = await watching();
    // SQLite cannot create its journal then, as if the folder was gone.
    final blocker = Directory(fixture.path('movietracker.db-journal'))
      ..createSync();

    await expectLater(
      library.setStatus(item.id, MediaStatus.watched),
      throwsA(
        isA<StorageException>()
            .having((e) => e.problem, 'problem', StorageProblem.unavailable)
            .having((e) => '$e', 'text', isNot(contains(item.title))),
      ),
    );
    blocker.deleteSync();

    expect(await fixture.item(item.id), item);
    expect(await fixture.viewingDays(item.id), isEmpty);
    expect(await library.setStatus(item.id, MediaStatus.watched), isNotNull);
  });
}
