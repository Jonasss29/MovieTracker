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

/// The words of a language that [parseReleaseDate] understands. The app brings
/// them along, because the core contains no texts.
class DateWords {
  DateWords({
    required List<List<String>> months,
    required String today,
    required String tomorrow,
  }) : _months = [
         for (final names in months)
           [for (final name in names) name.toLowerCase()],
       ],
       _today = today.toLowerCase(),
       _tomorrow = tomorrow.toLowerCase() {
    if (months.length != DateTime.monthsPerYear) {
      throw ArgumentError('A year has 12 months');
    }
  }

  /// All names for each month. A short one is only needed if the long one does
  /// not begin with it, such as `Mrz` for `März`.
  final List<List<String>> _months;
  final String _today;
  final String _tomorrow;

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
/// A year alone is refused with [InvalidReason.monthMissing].
ReleaseDate? parseReleaseDate(
  String text, {
  required Day today,
  required DateWords words,
}) {
  final value = text.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  if (value.isEmpty) return null;
  if (value == words._today) return ReleaseDate.onDay(today);
  if (value == words._tomorrow) return ReleaseDate.onDay(today.next);
  if (RegExp(r'^\d{4}$').hasMatch(value)) {
    throw const InvalidItemException([
      (field: ItemField.releaseDate, reason: InvalidReason.monthMissing),
    ]);
  }

  RegExpMatch? match(String pattern) =>
      RegExp('^$pattern\$', unicode: true).firstMatch(value);
  const number = r'(\d{1,2})';
  const year = r'(\d{4}|\d{2})';
  const separator = ' ?[-./ ] ?';
  ReleaseDate? date;
  if (match('(?:$number\\.? ?)?(\\p{L}+)\\.?(?: ?$year)?') case final found?) {
    date = _toDate(today, found[1], words._month(found[2]!), found[3]);
  } else if (match(r'(\d{4})-(\d{1,2})(?:-(\d{1,2}))?') case final found?) {
    date = _toDate(today, found[3], int.parse(found[2]!), found[1]);
  } else if (match(number) case final found?) {
    date = _toDate(today, null, int.parse(found[1]!), null);
  } else if (match('$number$separator$number$separator$year')
      case final found?) {
    date = _toDate(today, found[1], int.parse(found[2]!), found[3]);
  } else if (match('$number$separator$number\\.?') case final found?
      when int.parse(found[2]!) <= 12) {
    date = _toDate(today, found[1], int.parse(found[2]!), null);
  } else if (match('$number$separator$year') case final found?) {
    date = _toDate(today, null, int.parse(found[1]!), found[2]);
  }
  return date ?? (throw _notUnderstood(ItemField.releaseDate));
}

/// Null if there is no such date.
ReleaseDate? _toDate(Day today, String? dayText, int? month, String? yearText) {
  if (month == null) return null;
  final day = dayText == null ? null : int.parse(dayText);
  if (yearText != null) {
    final year = int.parse(yearText);
    return ReleaseDate.tryFrom(
      yearText.length == 2 ? 2000 + year : year,
      month,
      day,
    );
  }
  // February 29 can be up to eight years away.
  for (var year = today.year; year <= today.year + 8; year++) {
    final date = ReleaseDate.tryFrom(year, month, day);
    if (date != null && !date.isBefore(today)) return date;
  }
  return null;
}

InvalidItemException _notUnderstood(ItemField field) =>
    InvalidItemException([(field: field, reason: InvalidReason.notUnderstood)]);
