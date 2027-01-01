import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

void main() {
  test('days are read and written in one form', () {
    expect('${Day.tryParse('2027-03-04')}', '2027-03-04');
    expect(Day.tryParse('2028-02-29'), Day(2028, 2, 29));
    for (final wrong in ['2027-02-29', '2027-13-01', '2027-3-4', '2027-03']) {
      expect(Day.tryParse(wrong), isNull, reason: wrong);
    }
    expect(() => Day(2027, 4, 31), throwsArgumentError);
  });

  test('a day is the one where the user is', () {
    final lateEvening = DateTime(2026, 12, 31, 23, 59);

    expect(Day.of(lateEvening), Day(2026, 12, 31));
    expect(Day.of(lateEvening.toUtc()), Day(2026, 12, 31));
  });

  test('days are compared by date', () {
    expect(Day(2027, 1, 1).isAfter(Day(2026, 12, 31)), isTrue);
    expect(Day(2027, 1, 1).isAfter(Day(2027, 1, 1)), isFalse);
  });

  test('a day knows the ones around it', () {
    expect(Day(2027, 2, 28).plus(1), Day(2027, 3, 1));
    expect(Day(2026, 12, 31).plus(2), Day(2027, 1, 2));
    expect(Day(2027, 1, 1).plus(-2), Day(2026, 12, 30));
    expect(Day(2027, 1, 1).plus(0), Day(2027, 1, 1));
  });

  test('the days between two days are counted in the calendar', () {
    // With a change to summer time in between, which has only 23 hours.
    expect(Day(2027, 3, 29).daysSince(Day(2027, 3, 27)), 2);
    expect(Day(2027, 1, 1).daysSince(Day(2026, 12, 29)), 3);
    expect(Day(2026, 12, 29).daysSince(Day(2027, 1, 1)), -3);
    expect(Day(2026, 12, 29).daysSince(Day(2026, 12, 29)), 0);
  });

  test('release dates move by days or by months', () {
    for (final (date, next) in [
      (ReleaseDate(2027, 2, 28), ReleaseDate(2027, 3, 1)),
      (ReleaseDate(2026, 12, 31), ReleaseDate(2027, 1, 1)),
      (ReleaseDate(2027, 3), ReleaseDate(2027, 4)),
      (ReleaseDate(2026, 12), ReleaseDate(2027, 1)),
    ]) {
      expect(date.plus(1), next);
      expect(next.plus(-1), date);
    }
  });

  test('release dates keep whether the day is known', () {
    expect('${ReleaseDate.tryParse('2027-03')}', '2027-03');
    expect('${ReleaseDate.tryParse('2027-03-14')}', '2027-03-14');
    expect(ReleaseDate.tryParse('2027-03'), isNot(ReleaseDate(2027, 3, 1)));
    for (final wrong in ['2027', '2027-13', '2027-02-30', 'soon']) {
      expect(ReleaseDate.tryParse(wrong), isNull, reason: wrong);
    }
  });

  test('something is released on its day or after its month', () {
    final day = ReleaseDate(2026, 12, 29);
    expect(day.isReleasedOn(Day(2026, 12, 28)), isFalse);
    expect(day.isReleasedOn(Day(2026, 12, 29)), isTrue);

    final month = ReleaseDate(2026, 12);
    expect(month.isReleasedOn(Day(2026, 12, 31)), isFalse);
    expect(month.isReleasedOn(Day(2027, 1, 1)), isTrue);
  });
}
