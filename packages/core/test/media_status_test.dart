import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

void main() {
  test('codes match the specification', () {
    expect(MediaType.values.map((type) => type.code), ['movie', 'series']);
    expect(MediaStatus.values.map((status) => status.code), [
      'watching',
      'watchlist',
      'awaiting_episodes',
      'paused',
      'watched',
      'dropped',
    ]);
  });

  test('only series can wait for episodes', () {
    expect(MediaStatus.values.where((s) => !s.isAllowedFor(MediaType.movie)), [
      MediaStatus.awaitingEpisodes,
    ]);
    expect(
      MediaStatus.values.every((s) => s.isAllowedFor(MediaType.series)),
      isTrue,
    );
  });
}
