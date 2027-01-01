import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

void main() {
  MediaItem item(
    MediaStatus status, {
    ReleaseDate? date,
    int? year,
    bool isHidden = false,
  }) {
    final now = DateTime.utc(2026, 12, 29);
    return MediaItem(
      id: 'id',
      type: MediaType.series,
      title: 'Salt Border',
      status: status,
      statusChangedAt: now,
      createdAt: now,
      updatedAt: now,
      year: year,
      releaseDate: date,
      releaseHintHidden: isHidden,
    );
  }

  final waiting = [MediaStatus.watchlist, MediaStatus.awaitingEpisodes];

  for (final status in waiting) {
    test('${status.code} is new from its day on', () {
      final it = item(status, date: ReleaseDate(2027, 3, 14), year: 2027);

      expect(it.releaseState(Day(2027, 3, 13)), ReleaseState.upcoming);
      expect(it.releaseState(Day(2027, 3, 14)), ReleaseState.newlyReleased);
      expect(it.releaseState(Day(2028, 3, 14)), ReleaseState.newlyReleased);
    });

    test('${status.code} is new when its month is over', () {
      final it = item(status, date: ReleaseDate(2027, 3), year: 2027);

      expect(it.releaseState(Day(2027, 3, 31)), ReleaseState.upcoming);
      expect(it.releaseState(Day(2027, 4, 1)), ReleaseState.newlyReleased);
    });

    test('${status.code} is not new without the hint', () {
      final it = item(status, date: ReleaseDate(2026, 11), isHidden: true);

      expect(it.releaseState(Day(2026, 12, 29)), ReleaseState.released);
    });
  }

  test('only a year is enough on the watchlist, and never new', () {
    final it = item(MediaStatus.watchlist, year: 2027);

    expect(it.releaseState(Day(2026, 12, 31)), ReleaseState.upcoming);
    expect(it.releaseState(Day(2027, 1, 1)), ReleaseState.released);
  });

  test('is not known without a date', () {
    final today = Day(2026, 12, 29);

    expect(item(MediaStatus.watchlist).releaseState(today), isNull);
    expect(
      item(MediaStatus.awaitingEpisodes, year: 2030).releaseState(today),
      isNull,
    );
  });

  test('does not exist for anything else', () {
    for (final status in MediaStatus.values) {
      if (waiting.contains(status)) continue;
      expect(
        item(status, year: 2030).releaseState(Day(2026, 12, 29)),
        isNull,
        reason: status.code,
      );
    }
  });
}
