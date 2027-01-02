/// What values a media item can have and how they depend on each other
/// (SPEC.md §2). Only looks at values and never at the database.
library;

import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/item_input.dart';
import 'package:movietracker_core/src/media_item.dart';
import 'package:movietracker_core/src/media_status.dart';
import 'package:movietracker_core/src/media_type.dart';

enum ItemField {
  title,
  type,
  year,
  status,
  season,
  episode,
  position,
  rating,
  note,
  details,
  link,
  lastWatchedOn,
  releaseDate,
  completedOn,
  tags,
}

enum InvalidReason {
  missing,
  tooLong,
  outOfRange,
  inFuture,

  /// Not a web address with `http://` or `https://`.
  noLink,

  /// Does not exist for this type or status.
  notApplicable,

  /// Only for text that the user has typed, see `text_input.dart`.
  notUnderstood,

  /// The same for a date with a day that is not in the calendar.
  noSuchDay,

  /// A release date that is only a year.
  monthMissing,
}

typedef InvalidField = ({ItemField field, InvalidReason reason});

/// Names the fields, but not what was entered.
class InvalidItemException implements Exception {
  const InvalidItemException(this.fields);

  final List<InvalidField> fields;

  @override
  String toString() => 'InvalidItemException($fields)';
}

const _titleLength = 300;
const _noteLength = 500;
const _detailsLength = 20000;
const _linkLength = 4096;
const _tagLength = 50;
const _firstYear = 1880;
const _yearsAhead = 10;
const _lastPosition = 99 * 3600 + 59 * 60 + 59;

/// Turns [input] into a media item. Fields that do not exist for its type and
/// status are left out (SPEC.md §5).
///
/// Throws an [InvalidItemException] if a value is not allowed.
MediaItem buildItem(
  NewItem input, {
  required String id,
  required Day today,
  required DateTime now,
}) {
  final NewItem(:type, :status, :completedOn) = input;
  final isWatched = status == MediaStatus.watched;
  final isWaiting = status == MediaStatus.awaitingEpisodes;
  final hasStarted = const {
    MediaStatus.watching,
    MediaStatus.paused,
    MediaStatus.dropped,
  }.contains(status);
  final hasEpisode = type == MediaType.series && (hasStarted || isWaiting);
  final hasRating = isWatched || isWaiting || status == MediaStatus.dropped;
  final (title, year) = splitTitle(input.title, input.year, today);
  var item = MediaItem(
    id: id,
    type: type,
    title: title,
    year: year,
    status: status,
    statusChangedAt: now,
    season: hasEpisode ? input.season : null,
    episode: hasEpisode ? input.episode : null,
    positionSeconds: hasStarted ? input.positionSeconds : null,
    ratingTenths: hasRating ? input.ratingTenths : null,
    favorite: input.favorite,
    note: _cleanNote(input.note),
    details: _blankToNull(input.details),
    link: _clean(input.link),
    createdAt: now,
    updatedAt: now,
  );
  if (hasReleaseDate(status)) {
    item = withReleaseDate(item, input.releaseDate, today);
  }
  if (hasEpisode && (_hasEpisode(item) || status == MediaStatus.watching)) {
    item = item.copyWith(
      season: () => item.season ?? 1,
      episode: () => item.episode ?? 1,
    );
  }
  _throwIfAny([
    ...validateItem(item, today),
    if (isWatched && completedOn != null)
      if (watchedOnProblem(completedOn, today) case final reason?)
        (field: ItemField.completedOn, reason: reason),
    for (final name in input.tags) ?_tagProblem(_cleanTagName(name)),
  ]);
  return item.copyWith(
    lastWatchedOn: () => isWatched
        ? completedOn
        : hasStarted
        ? today
        : null,
  );
}

/// Everything that is wrong with [input], in the order of the fields. Empty if
/// it can be saved.
List<InvalidField> validateNewItem(NewItem input, {required Day today}) {
  try {
    buildItem(input, id: '', today: today, now: DateTime(today.year));
    return const [];
  } on InvalidItemException catch (error) {
    return error.fields;
  }
}

/// Applies [edit] to [item] together with everything that depends on it.
///
/// Throws an [InvalidItemException] if a value is not allowed.
MediaItem editItem(
  MediaItem item,
  ItemEdit edit, {
  required Day today,
  required DateTime now,
}) {
  final ItemEdit(:note, :details, :link, :lastWatchedOn) = edit;
  var changed = withType(item, edit.type ?? item.type, today: today, now: now);
  if (edit.releaseDate case final releaseDate?) {
    changed = withReleaseDate(changed, releaseDate(), today);
  }
  changed = _withProgress(
    changed,
    season: edit.season,
    episode: edit.episode,
    position: edit.positionSeconds,
    today: today,
  );
  var title = changed.title;
  var year = changed.year;
  if (edit.year case final newYear?) year = newYear();
  if (edit.title case final newTitle?) {
    (title, year) = splitTitle(newTitle, year, today);
  }
  changed = changed.copyWith(
    title: title,
    year: () => year,
    ratingTenths: edit.ratingTenths,
    favorite: edit.favorite,
    note: note == null ? null : () => _cleanNote(note()),
    details: details == null ? null : () => _blankToNull(details()),
    link: link == null ? null : () => _clean(link()),
    lastWatchedOn: lastWatchedOn,
    releaseHintHidden: edit.releaseHintHidden,
  );
  _throwIfAny([
    ...validateItem(changed, today, before: item),
    if (item.status == MediaStatus.watched &&
        changed.lastWatchedOn != item.lastWatchedOn)
      (field: ItemField.lastWatchedOn, reason: InvalidReason.notApplicable),
  ]);
  return changed;
}

void _throwIfAny(List<InvalidField> problems) {
  if (problems.isNotEmpty) throw InvalidItemException(problems);
}

/// A year at the end of a title.
typedef TitleYear = ({
  String title,
  int year,

  /// Whether it is in brackets. Otherwise it may belong to the title.
  bool isCertain,
});

/// Finds the year in `Salt Border (1987)` and `Salt Border 1987`. Returns null
/// if there is none or if it is not allowed as a year.
TitleYear? findYear(String title, Day today) {
  final match = RegExp(
    r'^(.*\S)(?:\s*\((\d{4})\)|\s+(\d{4}))$',
    dotAll: true,
  ).firstMatch(title.trim());
  if (match == null) return null;
  final inBrackets = match[2];
  final year = int.parse(inBrackets ?? match[3]!);
  return isYear(year, today)
      ? (title: match[1]!, year: year, isCertain: inBrackets != null)
      : null;
}

/// Takes the year out of a title such as `Salt Border (1987)`, unless there
/// already is another [year] (SPEC.md §2.5).
(String, int?) splitTitle(String title, int? year, Day today) {
  final cleaned = _cleanTitle(title);
  final found = findYear(cleaned, today);
  return found != null &&
          found.isCertain &&
          (year == null || year == found.year)
      ? (found.title, found.year)
      : (cleaned, year);
}

String _cleanTitle(String title) =>
    title.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Tidies up the [name] of a tag (SPEC.md §2.4).
///
/// Throws an [InvalidItemException] if nothing is left or too much.
String toTagName(String name) {
  final cleaned = _cleanTagName(name);
  _throwIfAny([?_tagProblem(cleaned)]);
  return cleaned;
}

String _cleanTagName(String name) =>
    _cleanTitle(name.replaceFirst(RegExp(r'^[\s#]+'), ''));

InvalidField? _tagProblem(String name) {
  if (name.isEmpty) {
    return (field: ItemField.tags, reason: InvalidReason.missing);
  }
  return name.runes.length > _tagLength
      ? (field: ItemField.tags, reason: InvalidReason.tooLong)
      : null;
}

/// Fits [note] into one line.
String? _cleanNote(String? note) =>
    _clean(note?.replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' '));

String? _clean(String? text) => _blankToNull(text?.trim());

String? _blankToNull(String? text) =>
    text == null || text.trim().isEmpty ? null : text;

/// Everything that is wrong with [item], in the order of the fields.
///
/// With [before], only what has changed is checked. So a date that is in the
/// future because the clock was set back does not block other changes.
List<InvalidField> validateItem(
  MediaItem item,
  Day today, {
  MediaItem? before,
}) {
  final found = <InvalidField>[];

  void check<T extends Object>(
    ItemField field,
    T? Function(MediaItem item) read,
    InvalidReason? Function(T value) problem,
  ) {
    final value = read(item);
    if (value == null || before != null && read(before) == value) return;
    final reason = problem(value);
    if (reason != null) found.add((field: field, reason: reason));
  }

  InvalidReason? within(int value, int first, int last) =>
      value < first || value > last ? InvalidReason.outOfRange : null;
  // Counts an emoji as one character, not as two.
  InvalidReason? atMost(String text, int length) =>
      text.runes.length > length ? InvalidReason.tooLong : null;
  InvalidReason? year(int value) =>
      isYear(value, today) ? null : InvalidReason.outOfRange;
  final isSeries = item.type == MediaType.series;

  check(
    ItemField.title,
    (item) => item.title,
    (title) =>
        title.isEmpty ? InvalidReason.missing : atMost(title, _titleLength),
  );
  check(ItemField.year, (item) => item.year, year);
  check(
    ItemField.status,
    (item) => item.status,
    (status) =>
        status.isAllowedFor(item.type) ? null : InvalidReason.notApplicable,
  );
  for (final (field, read, other) in [
    (ItemField.season, (MediaItem item) => item.season, item.episode),
    (ItemField.episode, (MediaItem item) => item.episode, item.season),
  ]) {
    check(
      field,
      read,
      (number) =>
          isSeries ? within(number, 1, 9999) : InvalidReason.notApplicable,
    );
    if (read(item) == null && other != null) {
      found.add((field: field, reason: InvalidReason.missing));
    }
  }
  check(
    ItemField.position,
    (item) => item.positionSeconds,
    (position) => hasPosition(item.status)
        ? within(position, 0, _lastPosition)
        : InvalidReason.notApplicable,
  );
  check(
    ItemField.rating,
    (item) => item.ratingTenths,
    (rating) => within(rating, 0, 100),
  );
  check(
    ItemField.note,
    (item) => item.note,
    (note) => atMost(note, _noteLength),
  );
  check(
    ItemField.details,
    (item) => item.details,
    (details) => atMost(details, _detailsLength),
  );
  check(
    ItemField.link,
    (item) => item.link,
    (link) => isLink(link) ? atMost(link, _linkLength) : InvalidReason.noLink,
  );
  check(
    ItemField.lastWatchedOn,
    (item) => item.lastWatchedOn,
    (day) => watchedOnProblem(day, today),
  );
  check(
    ItemField.releaseDate,
    (item) => item.releaseDate,
    (date) => hasReleaseDate(item.status)
        ? year(date.year)
        : InvalidReason.notApplicable,
  );
  return found;
}

/// The first and the last year that can be saved.
({int first, int last}) allowedYears(Day today) =>
    (first: _firstYear, last: today.year + _yearsAhead);

/// What is wrong with a [day] on which something was watched.
InvalidReason? watchedOnProblem(Day day, Day today) => day.isAfter(today)
    ? InvalidReason.inFuture
    : isYear(day.year, today)
    ? null
    : InvalidReason.outOfRange;

bool isYear(int value, Day today) {
  final (:first, :last) = allowedYears(today);
  return value >= first && value <= last;
}

/// Whether [text] is a link that can be saved, apart from its length.
bool isLink(String text) {
  if (RegExp(r'[\x00-\x1f\x7f]').hasMatch(text)) return false;
  final uri = Uri.tryParse(text);
  return uri != null &&
      const {'http', 'https'}.contains(uri.scheme) &&
      uri.host.isNotEmpty;
}

bool _hasEpisode(MediaItem item) => item.season != null || item.episode != null;

/// Whether media items with this status wait for something.
bool hasReleaseDate(MediaStatus status) => const {
  MediaStatus.watchlist,
  MediaStatus.awaitingEpisodes,
}.contains(status);

/// Whether media items with this status are in the middle of something.
bool hasPosition(MediaStatus status) =>
    !const {MediaStatus.watched, MediaStatus.awaitingEpisodes}.contains(status);

/// Sets what is not null and changes the fields that depend on it
/// (SPEC.md §2.2).
MediaItem _withProgress(
  MediaItem item, {
  required int? season,
  required int? episode,
  required int? Function()? position,
  required Day today,
  bool countsAsWatching = true,
}) {
  final hasEpisode = season != null || episode != null || _hasEpisode(item);
  final newSeason = season ?? item.season ?? (hasEpisode ? 1 : null);
  final newEpisode = episode ?? item.episode ?? (hasEpisode ? 1 : null);
  final isOtherEpisode = newSeason != item.season || newEpisode != item.episode;
  final newPosition = position != null
      ? position()
      : isOtherEpisode
      ? null
      : item.positionSeconds;
  if (!isOtherEpisode && newPosition == item.positionSeconds) return item;
  return item.copyWith(
    season: () => newSeason,
    episode: () => newEpisode,
    positionSeconds: () => newPosition,
    lastWatchedOn:
        countsAsWatching &&
            !const {
              MediaStatus.watchlist,
              MediaStatus.watched,
            }.contains(item.status)
        ? () => today
        : null,
  );
}

/// Takes one [step] from the current episode. Changes nothing if the step
/// leads back from the first one (SPEC.md §4.2).
///
/// Throws an [InvalidItemException] if there is no episode to start from.
MediaItem withEpisodeStep(MediaItem item, EpisodeStep step, Day today) {
  final MediaItem(:season, :episode) = item;
  if (season == null || episode == null) {
    throw InvalidItemException([
      (
        field: ItemField.episode,
        reason: item.type == MediaType.movie
            ? InvalidReason.notApplicable
            : InvalidReason.missing,
      ),
    ]);
  }
  final isBack = step == EpisodeStep.back;
  if (isBack && episode == 1) return item;
  var changed = _withProgress(
    item,
    season: step == EpisodeStep.nextSeason ? season + 1 : season,
    episode: switch (step) {
      EpisodeStep.forward => episode + 1,
      EpisodeStep.back => episode - 1,
      EpisodeStep.nextSeason => 1,
    },
    position: null,
    today: today,
    countsAsWatching: !isBack,
  );
  // What the user has waited for is out, and now they are watching it.
  if (!isBack &&
      item.status == MediaStatus.awaitingEpisodes &&
      (item.releaseDate?.isReleasedOn(today) ?? false)) {
    changed = withReleaseDate(changed, null, today);
  }
  _throwIfAny(validateItem(changed, today, before: item));
  return changed;
}

/// Turns a series that is watched into one that waits for its next season
/// (SPEC.md §4.4). The day stays.
///
/// Throws an [InvalidItemException] for a movie.
MediaItem withMoreEpisodes(
  MediaItem item, {
  required Day today,
  required DateTime now,
}) {
  final changed = withStatus(
    item,
    MediaStatus.awaitingEpisodes,
    today: today,
    now: now,
  ).copyWith(season: () => (item.season ?? 1) + 1, episode: () => 1);
  _throwIfAny(validateItem(changed, today, before: item));
  return changed;
}

/// Goes back to the beginning, to watch [item] once more (SPEC.md §4.3).
MediaItem fromBeginning(MediaItem item) {
  final first = item.type == MediaType.series ? 1 : null;
  return item.copyWith(
    season: () => first,
    episode: () => first,
    positionSeconds: () => null,
  );
}

/// Moves [item] to [status] and changes the fields that depend on it
/// (SPEC.md §2.2).
///
/// For [MediaStatus.watched], [lastCompletedOn] is the day of the last viewing.
MediaItem withStatus(
  MediaItem item,
  MediaStatus status, {
  required Day today,
  required DateTime now,
  Day? lastCompletedOn,
}) {
  final startsSeries =
      status == MediaStatus.watching &&
      item.type == MediaType.series &&
      !_hasEpisode(item);
  return item.copyWith(
    status: status,
    statusChangedAt: now,
    season: startsSeries ? () => 1 : null,
    episode: startsSeries ? () => 1 : null,
    positionSeconds: startsSeries || !hasPosition(status) ? () => null : null,
    lastWatchedOn: switch (status) {
      MediaStatus.watching => () => today,
      MediaStatus.watched => () => lastCompletedOn,
      _ => null,
    },
    releaseDate: hasReleaseDate(status) ? null : () => null,
    releaseHintHidden: hasReleaseDate(status) ? null : false,
  );
}

/// Turns [item] into a movie or a series (SPEC.md §2.2).
MediaItem withType(
  MediaItem item,
  MediaType type, {
  required Day today,
  required DateTime now,
}) {
  if (type == item.type) return item;
  var changed = item.copyWith(type: type);
  if (type == MediaType.movie && _hasEpisode(item)) {
    // The position belongs to the episode.
    changed = changed.copyWith(
      season: () => null,
      episode: () => null,
      positionSeconds: () => null,
    );
  }
  if (!item.status.isAllowedFor(type)) {
    return withStatus(changed, MediaStatus.watching, today: today, now: now);
  }
  if (type == MediaType.series && item.status == MediaStatus.watching) {
    return changed.copyWith(
      season: () => 1,
      episode: () => 1,
      positionSeconds: () => null,
    );
  }
  return changed;
}

/// Sets the release date. On the watchlist, the year follows it as long as
/// nobody has entered another one (SPEC.md §2.6).
MediaItem withReleaseDate(MediaItem item, ReleaseDate? date, Day today) {
  if (date == item.releaseDate) return item;
  final yearFollows =
      date != null &&
      item.status == MediaStatus.watchlist &&
      (item.year == null || item.year == item.releaseDate?.year);
  return item.copyWith(
    releaseDate: () => date,
    // No hint for something that was already out when it was entered.
    releaseHintHidden: date != null && date.isReleasedOn(today),
    year: yearFollows ? () => date.year : null,
  );
}
