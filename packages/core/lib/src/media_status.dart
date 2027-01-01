import 'package:movietracker_core/src/media_type.dart';

/// Where the user stands with a media item (SPEC.md §1.2).
enum MediaStatus {
  watching('watching'),
  watchlist('watchlist'),

  /// Everything released so far is watched. Only for series.
  awaitingEpisodes('awaiting_episodes'),
  paused('paused'),
  watched('watched'),
  dropped('dropped');

  const MediaStatus(this.code);

  /// Value in the database and in exports. Never change it.
  final String code;

  /// Where the next step leads (SPEC.md §4.3).
  MediaStatus get next => this == watching ? watched : watching;

  bool isAllowedFor(MediaType type) =>
      this != awaitingEpisodes || type == MediaType.series;
}
