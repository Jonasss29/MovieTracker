/// Reads what the user types into a field (SPEC.md §2.5).
///
/// Every function returns null for an empty field. It throws an
/// [InvalidItemException] if it does not understand the text. Whether a value
/// is allowed is checked when it is saved.
library;

import 'package:movietracker_core/src/dates.dart';
import 'package:movietracker_core/src/item_rules.dart';

/// Reads `1:23:45` and `47:10` as seconds. Without hours, there can be more
/// than 59 minutes.
int? parsePosition(String text) {
  final value = text.trim();
  if (value.isEmpty) return null;
  final match = RegExp(r'^(?:(\d{1,2}):([0-5]?\d)|(\d{1,3})):([0-5]\d)$')
      .firstMatch(value);
  if (match == null) throw _notUnderstood(ItemField.position);
  int part(int group) => int.parse(match[group] ?? '0');
  return part(1) * 3600 + (part(2) + part(3)) * 60 + part(4);
}

/// Reads `8`, `8,5` and `8.5` as tenths and rounds everything behind them.
int? parseRating(String text) {
  final value = text.trim();
  if (value.isEmpty) return null;
  final match = RegExp(r'^(\d{1,2})(?:[.,](\d)(\d)?\d*)?$').firstMatch(value);
  if (match == null) throw _notUnderstood(ItemField.rating);
  // With whole numbers, because 8.35 * 10 is a little less than 83.5.
  int digit(int group) => int.parse(match[group] ?? '0');
  return digit(1) * 10 + digit(2) + (digit(3) >= 5 ? 1 : 0);
}

/// Reads a year with four digits.
int? parseYear(String text) {
  final value = text.trim();
  if (value.isEmpty) return null;
  if (!RegExp(r'^\d{4}$').hasMatch(value)) {
    throw _notUnderstood(ItemField.year);
  }
  return int.parse(value);
}

/// Reads the number of a season or an episode, depending on [field].
int? parseNumber(ItemField field, String text) {
  final value = text.trim();
  if (value.isEmpty) return null;
  if (!RegExp(r'^\d{1,9}$').hasMatch(value)) throw _notUnderstood(field);
  return int.parse(value);
}

/// The words of a language that [parseReleaseDate] and [parseDay] understand.
/// The app brings them along, because the core contains no texts.
class DateWords {
  DateWords({
    required List<List<String>> months,
    required Map<String, int> days,
  }) : _months = [
         for (final names in months)
           [for (final name in names) name.toLowerCase()],
       ],
       _days = {
         for (final MapEntry(key: word, value: distance) in days.entries)
           word.toLowerCase(): distance,
       } {
    if (months.length != DateTime.monthsPerYear) {
      throw ArgumentError('A year has 12 months');
    }
  }

  /// All names for each month. A short one is only needed if the long one does
  /// not begin with it, such as `Mrz` for `März`.
  final List<List<String>> _months;

  /// How many days after today each word is, such as -1 for `yesterday`.
  final Map<String, int> _days;

  /// The month that [word] names or begins to name with at least three letters.
  int? _month(String word) {
    if (word.length < 3) return null;
    final found = [
      for (final (index, names) in _months.indexed)
        if (names.any((name) => name.startsWith(word))) index + 1,
    ];
    return found.length == 1 ? found.single : null;
  }
}

/// Reads a day or a month, such as `14.3.27`, `3/27`, `2027-03` and, with
/// [words], `14. March` or `tomorrow`. Without a year, the next possible one is
/// meant.
///
/// Refuses a day that does not exist with [InvalidReason.noSuchDay] and a year
/// alone with [InvalidReason.monthMissing].
ReleaseDate? parseReleaseDate(
  String text, {
  required Day today,
  required DateWords words,
}) {
  final value = _tidy(text);
  if (value.isEmpty) return null;
  if (words._days[value] case final distance?) {
    return ReleaseDate.onDay(today.plus(distance));
  }
  const field = ItemField.releaseDate;
  final parts = _splitDate(value, words, today);
  if (parts == null) {
    final isOnlyYear =
        RegExp(r'^\d{4}$').hasMatch(value) && isYear(int.parse(value), today);
    throw InvalidItemException([
      (
        field: field,
        reason: isOnlyYear
            ? InvalidReason.monthMissing
            : InvalidReason.notUnderstood,
      ),
    ]);
  }
  return _toDate(
    field,
    parts,
    // February 29 can be up to eight years away.
    years: [for (var ahead = 0; ahead <= 8; ahead++) today.year + ahead],
    fits: (date) => !date.isBefore(today),
  );
}

/// Reads a day that has been, such as `28.12.`, `28 12 26` and, with [words],
/// `28. December` or `yesterday`. Without a year, it is the one within the last
/// twelve months. [field] is the one the day is for.
///
/// Refuses a day that does not exist with [InvalidReason.noSuchDay].
Day? parseDay(
  ItemField field,
  String text, {
  required Day today,
  required DateWords words,
}) {
  final value = _tidy(text);
  if (value.isEmpty) return null;
  if (words._days[value] case final distance?) return today.plus(distance);
  final parts = _splitDate(value, words, today);
  if (parts?.day == null) throw _notUnderstood(field);
  final date = _toDate(
    field,
    parts!,
    years: [today.year, today.year - 1],
    fits: (date) => date.isReleasedOn(today),
  );
  return Day(date.year, date.month, date.day!);
}

String _tidy(String text) =>
    text.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// A date as it was typed. It may not exist.
typedef _DateParts = ({int? day, int month, int? year});

/// Null if [value] is no date. That is also the case for a year alone.
///
/// A year with two digits is in this century, unless that is too far away to
/// be allowed.
_DateParts? _splitDate(String value, DateWords words, Day today) {
  RegExpMatch? match(String pattern) =>
      RegExp('^$pattern\$', unicode: true).firstMatch(value);
  int fullYear(String digits) {
    final year = int.parse(digits);
    if (digits.length > 2) return year;
    return 2000 + year > allowedYears(today).last ? 1900 + year : 2000 + year;
  }

  _DateParts parts(String? day, String month, String? year) => (
    day: day == null ? null : int.parse(day),
    month: int.parse(month),
    year: year == null ? null : fullYear(year),
  );

  const number = r'(\d{1,2})';
  const year = r'(\d{4}|\d{2})';
  const separator = ' ?[-./ ] ?';
  if (match('(?:$number\\.? ?)?(\\p{L}+)\\.?(?: ?$year)?') case final found?) {
    final month = words._month(found[2]!);
    return month == null ? null : parts(found[1], '$month', found[3]);
  }
  if (match('(\\d{4})$separator$number(?:$separator$number)?')
      case final found?) {
    return parts(found[3], found[2]!, found[1]);
  }
  if (match(number) case final found?) return parts(null, found[1]!, null);
  if (match('$number$separator$number$separator$year') case final found?) {
    return parts(found[1], found[2]!, found[3]);
  }
  // Two numbers are a day and a month if they can be.
  if (match('$number$separator$number\\.?') case final found?
      when int.parse(found[2]!) <= 12) {
    return parts(found[1], found[2]!, null);
  }
  if (match('$number$separator$year') case final found?) {
    return parts(null, found[1]!, found[2]);
  }
  // The same without anything in between. Every number needs all its digits.
  if (match(r'(\d\d)(\d\d)(\d{4}|\d\d)?') case final found?
      when int.parse(found[2]!) <= 12) {
    return parts(found[1], found[2]!, found[3]);
  }
  if (match(r'(\d\d)(\d{4}|\d\d)') case final found?
      when int.parse(found[1]!) <= 12) {
    return parts(null, found[1]!, found[2]);
  }
  return null;
}

/// Without a year, takes the first of the [years] that [fits].
ReleaseDate _toDate(
  ItemField field,
  _DateParts parts, {
  required Iterable<int> years,
  required bool Function(ReleaseDate date) fits,
}) {
  final (:day, :month, :year) = parts;
  final date = year != null
      ? ReleaseDate.tryFrom(year, month, day)
      : [for (final year in years) ?ReleaseDate.tryFrom(year, month, day)]
            .where(fits)
            .firstOrNull;
  if (date != null) return date;
  // February 29 exists, but not every year.
  const leapYear = 2024;
  final exists = ReleaseDate.tryFrom(year ?? leapYear, month, day) != null;
  throw day == null || exists
      ? _notUnderstood(field)
      : InvalidItemException([(field: field, reason: InvalidReason.noSuchDay)]);
}

InvalidItemException _notUnderstood(ItemField field) =>
    InvalidItemException([(field: field, reason: InvalidReason.notUnderstood)]);
