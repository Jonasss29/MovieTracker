import 'package:movietracker/formats.dart';
import 'package:movietracker/input/date_words.dart';
import 'package:movietracker/input/problem_text.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Understands a date while the user is typing it (SPEC.md §2.5). The field
/// keeps the text itself.
abstract class DateInput<T extends Object> {
  DateInput(this._texts, {required this.today});

  final AppLocalizations _texts;

  /// The day on the clock of the library.
  final Day Function() today;

  late final _words = dateWordsOf(_texts);

  /// On which day the text was typed. It keeps meaning the same when the next
  /// day begins.
  Day? typedOn;

  /// Null if [text] is empty.
  ///
  /// Throws an [InvalidItemException] if it cannot be understood.
  T? parse(String text);

  /// Null if [text] is empty, if it cannot be understood or if the year is not
  /// allowed.
  T? read(String text) {
    try {
      final date = parse(text);
      return date != null && isYear(_yearOf(date), today()) ? date : null;
    } on InvalidItemException {
      return null;
    }
  }

  /// The date in the way the app writes it, without words such as `yesterday`.
  /// Null if there is none in [text].
  String? writtenOut(String text) => switch (read(text)) {
    null => null,
    final date => _write(date),
  };

  /// The date that is [by] steps after the one in [text]. Null if there is
  /// nothing to count from or if it stays the same.
  String? step(String text, int by);

  /// What the app has understood, or examples of what it understands.
  String explain(String text);

  int _yearOf(T date);
  String _write(T date);
}

/// When something comes out.
class ReleaseInput extends DateInput<ReleaseDate> {
  ReleaseInput(super._texts, {required super.today});

  @override
  ReleaseDate? parse(String text) =>
      parseReleaseDate(text, today: typedOn ?? today(), words: _words);

  @override
  String? step(String text, int by) {
    final month = ReleaseDate(today().year, today().month);
    final next = text.trim().isEmpty
        ? month.plus(by > 0 ? by : 0)
        : read(text)?.plus(by);
    return next == null ? null : _write(next);
  }

  @override
  String explain(String text) {
    final date = read(text);
    if (date == null) {
      return withReleaseExamples(_texts.releaseDateExamples, today());
    }
    final words = formatReleaseDateInWords(_texts, date);
    return date.isReleasedOn(today()) ? _texts.alreadyReleased(words) : words;
  }

  @override
  int _yearOf(ReleaseDate date) => date.year;

  @override
  String _write(ReleaseDate date) => formatReleaseDate(_texts, date);
}

/// A day on which the user has watched something. Empty if it is not known.
class DayInput extends DateInput<Day> {
  DayInput(this.field, super._texts, {required super.today});

  /// The one the day is for.
  final ItemField field;

  @override
  Day? parse(String text) =>
      parseDay(field, text, today: typedOn ?? today(), words: _words);

  @override
  String? step(String text, int by) {
    final now = read(text);
    final next = text.trim().isEmpty ? today() : now?.plus(by);
    if (next == null) return null;
    // Also leads back from a day in the future.
    final day = next.isAfter(today()) ? today() : next;
    return day == now ? null : _write(day);
  }

  @override
  String explain(String text) {
    if (text.trim().isEmpty) return _texts.dayUnknown;
    final day = read(text);
    if (day == null) return dayExamples(_texts, today());
    final words = formatReleaseDateInWords(_texts, ReleaseDate.onDay(day));
    return day.isAfter(today()) ? _texts.dayAhead(words) : words;
  }

  @override
  int _yearOf(Day date) => date.year;

  @override
  String _write(Day date) => formatDay(_texts, date);
}
