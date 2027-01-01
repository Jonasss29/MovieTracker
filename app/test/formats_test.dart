import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/l10n/generated/app_localizations_de.dart';
import 'package:movietracker_core/movietracker_core.dart';

void main() {
  test('positions always have hours', () {
    expect(formatPosition(0), '0:00:00');
    expect(formatPosition(2830), '0:47:10');
    expect(formatPosition(359999), '99:59:59');
  });

  test('the host says where a link leads', () {
    for (final (link, expected) in [
      ('https://stream.example/watch?v=1#top', 'stream.example'),
      ('HTTP://Ada:secret@Stream.Example:8080', 'stream.example'),
      ('https://käse.example/', 'käse.example'),
      ('https://%ff.example/', '%FF.example'),
    ]) {
      expect(linkHost(link), expected);
    }
  });

  test('the further away a day is, the less exact it gets', () {
    final texts = AppLocalizationsDe();
    final today = Day(2026, 12, 29);
    for (final (day, expected) in [
      (Day(2026, 12, 29), 'heute'),
      (Day(2026, 12, 28), 'gestern'),
      (Day(2026, 12, 27), 'vor 2 Tagen'),
      (Day(2026, 12, 16), 'vor 13 Tagen'),
      (Day(2026, 12, 15), 'vor 2 Wochen'),
      (Day(2026, 10, 31), 'vor 8 Wochen'),
      (Day(2026, 10, 30), 'vor 2 Monaten'),
      (Day(2024, 12, 30), 'vor 24 Monaten'),
      (Day(2024, 12, 29), 'vor 2 Jahren'),
      (Day(1990, 1, 1), 'vor 37 Jahren'),
    ]) {
      expect(formatAgo(texts, day, today), expected, reason: '$day');
    }
  });
}
