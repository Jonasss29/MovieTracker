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

  Future<MediaItem> series({
    MediaStatus status = MediaStatus.watching,
    int? season = 2,
    int? episode = 5,
    int? positionSeconds = 60,
    ReleaseDate? releaseDate,
  }) => fixture.add(
    type: MediaType.series,
    status: status,
    season: season,
    episode: episode,
    positionSeconds: positionSeconds,
    releaseDate: releaseDate,
  );

  /// A series on the watchlist cannot be created with an episode.
  Future<MediaItem> seriesMovedTo(MediaStatus status) async {
    final item = await series();
    await library.setStatus(item.id, status);
    return fixture.item(item.id);
  }

  /// Changes something a day later and returns the result.
  Future<MediaItem> step(MediaItem item, EpisodeStep step) async {
    fixture.wait(const Duration(days: 1));
    await library.stepEpisode(item.id, step);
    return fixture.item(item.id);
  }

  Future<MediaItem> update(MediaItem item, ItemEdit edit) async {
    fixture.wait(const Duration(days: 1));
    await library.updateItem(item.id, edit);
    return fixture.item(item.id);
  }

  group('a step', () {
    for (final (step_, season, episode) in [
      (EpisodeStep.forward, 2, 6),
      (EpisodeStep.back, 2, 4),
      (EpisodeStep.nextSeason, 3, 1),
    ]) {
      test(
        '${step_.name} changes the episode and clears the position',
        () async {
          final before = await series();

          final after = await step(before, step_);

          expect((after.season, after.episode), (season, episode));
          expect(after.positionSeconds, isNull);
          expect(after.status, before.status);
          expect(after.updatedAt, fixture.now.toUtc());
        },
      );
    }

    test('forward and nextSeason count as watching, back does not', () async {
      final firstDay = fixture.today;
      var item = await step(await series(), EpisodeStep.back);
      expect(item.lastWatchedOn, firstDay);

      item = await step(item, EpisodeStep.forward);
      expect(item.lastWatchedOn, fixture.today);

      item = await step(item, EpisodeStep.nextSeason);
      expect(item.lastWatchedOn, fixture.today);
    });

    test('back ends at the first episode', () async {
      final item = await series(episode: 1);

      expect(await library.stepEpisode(item.id, EpisodeStep.back), isFalse);
      expect(await fixture.item(item.id), item);
    });

    test('needs an episode to start from', () async {
      final movie = await fixture.add(status: MediaStatus.watching);
      final unknown = await fixture.add(type: MediaType.series);

      for (final step in EpisodeStep.values) {
        await expectLater(
          library.stepEpisode(movie.id, step),
          throwsInvalid({ItemField.episode: InvalidReason.notApplicable}),
        );
        await expectLater(
          library.stepEpisode(unknown.id, step),
          throwsInvalid({ItemField.episode: InvalidReason.missing}),
        );
      }
    });

    test('is refused behind the largest number', () async {
      final item = await series(season: 9999, episode: 9999);

      await expectLater(
        library.stepEpisode(item.id, EpisodeStep.forward),
        throwsInvalid({ItemField.episode: InvalidReason.outOfRange}),
      );
      await expectLater(
        library.stepEpisode(item.id, EpisodeStep.nextSeason),
        throwsInvalid({ItemField.season: InvalidReason.outOfRange}),
      );
    });

    group('while waiting for episodes', () {
      Future<MediaItem> waiting(ReleaseDate date) => series(
        status: MediaStatus.awaitingEpisodes,
        positionSeconds: null,
        releaseDate: date,
      );

      test('clears a release date that is over', () async {
        final item = await step(
          await waiting(ReleaseDate(2026, 11)),
          EpisodeStep.forward,
        );

        expect(item.status, MediaStatus.awaitingEpisodes);
        expect(item.releaseDate, isNull);
        expect(item.releaseHintHidden, isFalse);
      });

      test('keeps one that is still to come', () async {
        final item = await step(
          await waiting(ReleaseDate(2027, 3)),
          EpisodeStep.forward,
        );

        expect(item.releaseDate, ReleaseDate(2027, 3));
      });

      test('keeps it on the way back', () async {
        final item = await step(
          await waiting(ReleaseDate(2026, 11)),
          EpisodeStep.back,
        );

        expect(item.releaseDate, ReleaseDate(2026, 11));
      });
    });
  });

  group('a number', () {
    test('sets only its own field and clears the position', () async {
      var item = await update(await series(), const ItemEdit(season: 4));
      expect((item.season, item.episode, item.positionSeconds), (4, 5, null));
      expect(item.lastWatchedOn, fixture.today);

      item = await update(item, const ItemEdit(episode: 7));
      expect((item.season, item.episode), (4, 7));
    });

    test('that stays the same keeps the position and the day', () async {
      final item = await series();
      fixture.wait(const Duration(days: 1));

      expect(
        await library.updateItem(
          item.id,
          const ItemEdit(season: 2, episode: 5),
        ),
        isFalse,
      );
      expect(await fixture.item(item.id), item);
    });

    test('brings the other one along if there is none yet', () async {
      for (final (edit, season, episode) in const [
        (ItemEdit(season: 3), 3, 1),
        (ItemEdit(episode: 3), 1, 3),
      ]) {
        final item = await update(
          await fixture.add(type: MediaType.series),
          edit,
        );

        expect((item.season, item.episode), (season, episode));
      }
    });

    test('has to be allowed', () async {
      final item = await series();

      await expectLater(
        library.updateItem(item.id, const ItemEdit(season: 0, episode: 10000)),
        throwsInvalid({
          ItemField.season: InvalidReason.outOfRange,
          ItemField.episode: InvalidReason.outOfRange,
        }),
      );
    });
  });

  group('the position', () {
    test('can be set and cleared, which counts as watching', () async {
      var item = await update(
        await series(),
        ItemEdit(positionSeconds: () => 90),
      );
      expect(item.positionSeconds, 90);
      expect((item.season, item.episode), (2, 5));
      expect(item.lastWatchedOn, fixture.today);

      item = await update(item, ItemEdit(positionSeconds: () => null));
      expect(item.positionSeconds, isNull);
      expect(item.lastWatchedOn, fixture.today);
    });

    test('can come together with a new episode', () async {
      final item = await update(
        await series(),
        ItemEdit(episode: 6, positionSeconds: () => 90),
      );

      expect((item.episode, item.positionSeconds), (6, 90));
    });

    test('does not exist for what has been watched', () async {
      for (final status in [
        MediaStatus.watched,
        MediaStatus.awaitingEpisodes,
      ]) {
        final item = await seriesMovedTo(status);

        await expectLater(
          library.updateItem(item.id, ItemEdit(positionSeconds: () => 90)),
          throwsInvalid({ItemField.position: InvalidReason.notApplicable}),
          reason: status.code,
        );
      }
    });
  });

  group('the last day', () {
    test('stays on the watchlist', () async {
      final before = await seriesMovedTo(MediaStatus.watchlist);

      var item = await step(before, EpisodeStep.forward);
      item = await update(item, ItemEdit(positionSeconds: () => 90));

      expect((item.episode, item.positionSeconds), (6, 90));
      expect(item.lastWatchedOn, before.lastWatchedOn);
    });

    test('stays the one of the viewing if it is watched', () async {
      final before = await seriesMovedTo(MediaStatus.watched);

      for (final episode in [3, 8]) {
        final item = await update(before, ItemEdit(episode: episode));

        expect(item.episode, episode);
        expect(item.lastWatchedOn, before.lastWatchedOn);
      }
    });

    test('can be given together with a number', () async {
      final item = await update(
        await series(),
        ItemEdit(episode: 6, lastWatchedOn: () => Day(2026, 12, 24)),
      );

      expect(item.lastWatchedOn, Day(2026, 12, 24));
    });
  });

  group('the next step', () {
    for (final status in [
      MediaStatus.watchlist,
      MediaStatus.paused,
      MediaStatus.awaitingEpisodes,
      MediaStatus.dropped,
    ]) {
      test('after ${status.code} goes on watching', () async {
        final before = await seriesMovedTo(status);
        fixture.wait(const Duration(days: 1));

        final change = await library.takeNextStep(before.id);

        expect(change, (status: MediaStatus.watching, viewingId: null));
        final item = await fixture.item(before.id);
        expect(item.status, MediaStatus.watching);
        expect((item.season, item.episode), (2, 5));
        expect(item.positionSeconds, before.positionSeconds);
        expect(item.lastWatchedOn, fixture.today);
      });
    }

    test('after watching adds a viewing from today', () async {
      final before = await series();
      fixture.wait(const Duration(days: 1));

      final change = await library.takeNextStep(before.id);

      expect(change.status, MediaStatus.watched);
      final viewing = (await library.viewings(before.id)).single;
      expect(viewing.id, change.viewingId);
      expect(viewing.completedOn, fixture.today);
      final item = await fixture.item(before.id);
      expect(item.status, MediaStatus.watched);
      expect(item.positionSeconds, isNull);
    });

    test('after watched starts a series from the beginning', () async {
      final before = await seriesMovedTo(MediaStatus.watched);
      fixture.wait(const Duration(days: 1));

      await library.takeNextStep(before.id);

      final item = await fixture.item(before.id);
      expect(item.status, MediaStatus.watching);
      expect((item.season, item.episode, item.positionSeconds), (1, 1, null));
      expect(item.lastWatchedOn, fixture.today);
      expect(await fixture.viewingDays(before.id), hasLength(1));
    });

    test('after watched starts a movie without an episode', () async {
      final before = await fixture.add(status: MediaStatus.watched);

      await library.takeNextStep(before.id);

      final item = await fixture.item(before.id);
      expect(item.status, MediaStatus.watching);
      expect([item.season, item.episode], everyElement(isNull));
    });

    test('by hand goes on where a watched series has ended', () async {
      final before = await seriesMovedTo(MediaStatus.watched);

      final change = await library.setStatus(before.id, MediaStatus.watching);

      expect(change, (status: MediaStatus.watching, viewingId: null));
      final item = await fixture.item(before.id);
      expect((item.season, item.episode), (2, 5));
    });
  });

  group('more episodes to come', () {
    /// Finishes the series and returns the id of the viewing.
    Future<String> finish(MediaItem item) async =>
        (await library.takeNextStep(item.id)).viewingId!;

    test('wait for the next season without the viewing', () async {
      final before = await series();
      await library.addViewing(before.id);
      fixture.wait(const Duration(days: 1));
      final viewingId = await finish(before);
      await library.updateItem(before.id, ItemEdit(ratingTenths: () => 85));

      await library.expectMoreEpisodes(before.id, viewingId: viewingId);

      final item = await fixture.item(before.id);
      expect(item.status, MediaStatus.awaitingEpisodes);
      expect((item.season, item.episode, item.positionSeconds), (3, 1, null));
      expect(item.ratingTenths, 85);
      expect(item.lastWatchedOn, fixture.today);
      expect(await fixture.viewingDays(item.id), [Day(2026, 12, 29)]);
    });

    test('keep a day that the user has changed', () async {
      final before = await series();
      final viewingId = await finish(before);
      await library.updateViewing(viewingId, Day(2026, 12, 24));
      await library.expectMoreEpisodes(before.id, viewingId: viewingId);

      // The user chooses the next episode instead of the next season.
      final waiting = await fixture.item(before.id);
      await library.updateItem(
        before.id,
        ItemEdit(
          season: 2,
          episode: 6,
          lastWatchedOn: () => waiting.lastWatchedOn,
        ),
      );

      final item = await fixture.item(before.id);
      expect((item.season, item.episode), (2, 6));
      expect(item.lastWatchedOn, Day(2026, 12, 24));
    });

    test('do not exist for a movie', () async {
      final movie = await fixture.add(status: MediaStatus.watching);
      final viewingId = await finish(movie);

      await expectLater(
        library.expectMoreEpisodes(movie.id, viewingId: viewingId),
        throwsA(isA<InvalidItemException>()),
      );
      expect((await fixture.item(movie.id)).status, MediaStatus.watched);
      expect(await fixture.viewingDays(movie.id), hasLength(1));
    });

    test('need a series that has been watched, and its viewing', () async {
      final item = await series();
      final viewingId = await finish(item);
      final other = await seriesMovedTo(MediaStatus.watched);

      await expectLater(
        library.expectMoreEpisodes(other.id, viewingId: viewingId),
        throwsStateError,
      );
      await library.setStatus(item.id, MediaStatus.paused);
      await expectLater(
        library.expectMoreEpisodes(item.id, viewingId: viewingId),
        throwsStateError,
      );
    });
  });

  group('undo', () {
    test('takes everything back that belongs to finishing', () async {
      final before = await series();
      final viewingId = (await library.takeNextStep(before.id)).viewingId!;
      await library.updateViewing(
        viewingId,
        Day(2026, 12, 24),
        joinPrevious: true,
      );
      await library.updateItem(
        before.id,
        ItemEdit(ratingTenths: () => 85),
        joinPrevious: true,
      );
      await library.expectMoreEpisodes(before.id, viewingId: viewingId);
      await library.updateItem(
        before.id,
        ItemEdit(releaseDate: () => ReleaseDate(2027, 3)),
        joinPrevious: true,
      );
      fixture.wait(const Duration(hours: 1));

      expect(await library.undo(), isTrue);

      expect(
        await fixture.item(before.id),
        before.copyWith(updatedAt: fixture.now.toUtc()),
      );
      expect(await fixture.viewingDays(before.id), isEmpty);
    });

    test('does not join changes of different media items', () async {
      final first = await fixture.add(title: 'First');
      final second = await fixture.add(title: 'Second');
      await library.updateItem(first.id, const ItemEdit(favorite: true));
      await library.updateItem(
        second.id,
        const ItemEdit(favorite: true),
        joinPrevious: true,
      );

      await library.undo();

      expect((await fixture.item(first.id)).favorite, isTrue);
      expect((await fixture.item(second.id)).favorite, isFalse);
    });

    test('has nothing to join at the beginning', () async {
      final item = await fixture.add();
      await fixture.reopen();
      library = fixture.library;

      await library.updateItem(
        item.id,
        const ItemEdit(favorite: true),
        joinPrevious: true,
      );

      expect(await library.undo(), isTrue);
      expect(await library.undo(), isFalse);
      expect((await fixture.item(item.id)).favorite, isFalse);
    });

    test('takes an episode back with its position', () async {
      final before = await series();
      await library.stepEpisode(before.id, EpisodeStep.forward);

      await library.undo();

      final item = await fixture.item(before.id);
      expect((item.episode, item.positionSeconds), (5, 60));
    });
  });
}
