/// A day in the calendar of the user, without time and time zone.
class Day implements Comparable<Day> {
  /// Throws an [ArgumentError] if the day does not exist.
  Day(this.year, this.month, this.day) {
    if (!_exists(year, month, day)) throw ArgumentError('No such day');
  }

  /// The day [moment] belongs to where the user is.
  factory Day.of(DateTime moment) {
    final local = moment.toLocal();
    return Day(local.year, local.month, local.day);
  }

  Day._utc(DateTime date) : this(date.year, date.month, date.day);

  /// Reads `YYYY-MM-DD`.
  static Day? tryParse(String text) {
    final match = RegExp(r'^(\d{4})-(\d\d)-(\d\d)$').firstMatch(text);
    if (match == null) return null;
    final [year, month, day] = [
      for (var i = 1; i <= 3; i++) int.parse(match[i]!),
    ];
    return _exists(year, month, day) ? Day(year, month, day) : null;
  }

  final int year;
  final int month;
  final int day;

  Day get next => Day._utc(DateTime.utc(year, month, day + 1));

  Day get previous => Day._utc(DateTime.utc(year, month, day - 1));

  bool isAfter(Day other) => compareTo(other) > 0;

  /// How many days it is from [other] to this one.
  int daysSince(Day other) => DateTime.utc(
    year,
    month,
    day,
  ).difference(DateTime.utc(other.year, other.month, other.day)).inDays;

  @override
  int compareTo(Day other) => _number.compareTo(other._number);

  int get _number => (year * 100 + month) * 100 + day;

  @override
  bool operator ==(Object other) => other is Day && other._number == _number;

  @override
  int get hashCode => _number;

  /// `YYYY-MM-DD`, also the form in the database and in exports.
  @override
  String toString() => '${ReleaseDate(year, month)}-${_twoDigits(day)}';
}

/// When something is released. Often only the month is known.
class ReleaseDate implements Comparable<ReleaseDate> {
  /// Throws an [ArgumentError] if the date does not exist.
  ReleaseDate(this.year, this.month, [this.day]) {
    if (!_exists(year, month, day ?? 1)) throw ArgumentError('No such date');
  }

  ReleaseDate.onDay(Day day) : this(day.year, day.month, day.day);

  /// Returns null if the date does not exist.
  static ReleaseDate? tryFrom(int year, int month, [int? day]) =>
      _exists(year, month, day ?? 1) ? ReleaseDate(year, month, day) : null;

  /// Reads `YYYY-MM` and `YYYY-MM-DD`.
  static ReleaseDate? tryParse(String text) {
    final onlyMonth = text.length == 7;
    final first = Day.tryParse(onlyMonth ? '$text-01' : text);
    if (first == null) return null;
    return ReleaseDate(first.year, first.month, onlyMonth ? null : first.day);
  }

  final int year;
  final int month;
  final int? day;

  /// SPEC.md §2.6: without a day, the whole month has to be over.
  bool isReleasedOn(Day today) {
    final day = this.day;
    return day != null
        ? !Day(year, month, day).isAfter(today)
        : today.year * 12 + today.month > year * 12 + month;
  }

  /// Whether the day, or the whole month, is over.
  bool isBefore(Day today) {
    final day = this.day;
    return day != null
        ? today.isAfter(Day(year, month, day))
        : isReleasedOn(today);
  }

  /// One day further or, if only the month is known, one month.
  ReleaseDate get next => _moved(1);

  /// The opposite of [next].
  ReleaseDate get previous => _moved(-1);

  ReleaseDate _moved(int by) {
    final day = this.day;
    if (day != null) {
      return ReleaseDate.onDay(Day._utc(DateTime.utc(year, month, day + by)));
    }
    final first = DateTime.utc(year, month + by);
    return ReleaseDate(first.year, first.month);
  }

  /// In the same month, the one without a day comes last.
  @override
  int compareTo(ReleaseDate other) => _number.compareTo(other._number);

  int get _number => (year * 100 + month) * 100 + (day ?? 99);

  @override
  bool operator ==(Object other) =>
      other is ReleaseDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  /// `YYYY-MM` or `YYYY-MM-DD`, also the form in the database and in exports.
  @override
  String toString() => [
    '$year'.padLeft(4, '0'),
    _twoDigits(month),
    if (day != null) _twoDigits(day!),
  ].join('-');
}

bool _exists(int year, int month, int day) {
  final date = DateTime.utc(year, month, day);
  return date.year == year && date.month == month && date.day == day;
}

String _twoDigits(int number) => '$number'.padLeft(2, '0');
