/// Fills a new folder in `.test-artifacts/` with invented titles:
/// `dart run packages/core/tool/sample_data.dart 600`.
///
/// Never opens data that are already there.
library;

import 'dart:io';
import 'dart:math';

import 'package:movietracker_core/movietracker_core.dart';

Future<void> main(List<String> arguments) async {
  final count = arguments.length == 1 ? int.tryParse(arguments.single) : null;
  if (count == null || count < 1) {
    stderr.writeln('How many titles? For example 600.');
    exit(64);
  }
  final path = Platform.script
      .resolve('../../../.test-artifacts/sample-$count')
      .toFilePath();
  if (DataFolder.holdsData(path)) {
    stderr.writeln('$path has data already. Delete the folder first.');
    exit(1);
  }
  final folder = DataFolder.open(path);
  try {
    await addSampleData(folder, count, DateTime.now());
  } finally {
    folder.close();
  }
  stdout.writeln('$count titles in $path');
}

/// Creates a library in [folder] with [count] titles from the five years before
/// [end]. The same numbers always lead to the same titles.
Future<void> addSampleData(DataFolder folder, int count, DateTime end) async {
  final random = Random(count);
  T any<T>(List<T> values) => values[random.nextInt(values.length)];
  bool isOneOf(int number) => random.nextInt(number) == 0;

  final step = const Duration(days: 5 * 365) ~/ count;
  var now = end.subtract(step * count);
  await MediaLibrary.create(folder);
  final library = await MediaLibrary.open(
    folder,
    appVersion: '0',
    now: () => now,
  );
  try {
    for (var i = 0; i < count; i++) {
      now = now.add(step);
      final type = any(MediaType.values);
      final status = any([
        for (final status in MediaStatus.values)
          if (type == MediaType.series ||
              status != MediaStatus.awaitingEpisodes)
            status,
      ]);
      var title = '${any(_firstWords)} ${any(_secondWords)}';
      if (isOneOf(6)) title += ' ${2 + random.nextInt(4)}';
      if (isOneOf(8)) title = 'Die Geschichte von $title und ${any(_people)}';
      // As long as a title may be.
      if (i == count ~/ 2) title = ('$title ' * 50).substring(0, 299).trim();
      final hasEpisode = !isOneOf(5);
      await library.createItem(
        NewItem(
          title: title,
          type: type,
          status: status,
          year: isOneOf(7) ? null : 1950 + random.nextInt(now.year - 1950),
          season: hasEpisode ? 1 + random.nextInt(9) : null,
          episode: hasEpisode ? 1 + random.nextInt(24) : null,
          positionSeconds: hasEpisode && isOneOf(3)
              ? random.nextInt(7200)
              : null,
          ratingTenths: isOneOf(4) ? null : random.nextInt(101),
          favorite: isOneOf(8),
          note: isOneOf(3) ? 'Empfehlung von ${any(_people)}' : null,
          details: isOneOf(5) ? 'Zum Ausprobieren.\n' * 20 : null,
          link: isOneOf(4) ? null : 'https://stream.example/watch/$i',
          releaseDate: isOneOf(3)
              ? ReleaseDate.onDay(
                  Day.of(end.add(Duration(days: random.nextInt(200) - 60))),
                )
              : null,
          completedOn: isOneOf(6)
              ? null
              : Day.of(now.subtract(Duration(days: random.nextInt(900)))),
          tags: {for (var j = random.nextInt(5); j > 0; j--) any(_tags)}
              .toList(),
        ),
      );
    }
  } finally {
    await library.close();
  }
}

const _firstWords = [
  'Salt', 'Night', 'Echo', 'Fog', 'Über', 'Äußerste', 'Silent', 'Diode', //
  'Zweite', 'Öde', 'Copper', 'Winter', 'Élan', 'Paper', 'Ionen', 'Jahr',
];

const _secondWords = [
  'Border', 'Ferry', 'Harbour', 'Island', 'Straße', 'Übergang', 'Signal', //
  'Garden', 'Grenze', 'Märchen', 'Archive', 'Lighthouse', 'Öl', 'Nebel',
];

const _people = ['Mara', 'Jon', 'Ilse', 'Tarek'];

const _tags = [
  'Thriller', 'Komödie', 'Zu zweit', 'Kurz', 'Klassiker', 'Doku', //
  'Regentag', 'Untertitel', 'Ärgerlich gut', 'Mit sehr langem Namen',
];
