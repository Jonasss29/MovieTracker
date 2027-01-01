import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

import 'library_fixture.dart';

void main() {
  late LibraryFixture fixture;
  late MediaLibrary library;

  setUp(() async {
    fixture = await LibraryFixture.create();
    library = fixture.library;
  });

  Future<String> onlyViewing(MediaItem item) async =>
      (await library.viewings(item.id)).single.id;

  test('a new one is from today and changes the time of the item', () async {
    final before = await fixture.add();
    fixture.wait(const Duration(days: 1));

    final id = await library.addViewing(before.id);

    final viewing = (await library.viewings(before.id)).single;
    expect((viewing.id, viewing.completedOn), (id, fixture.today));
    expect(
      await fixture.item(before.id),
      before.copyWith(updatedAt: fixture.now.toUtc()),
    );
  });

  test(
    'the day can be changed and cleared, but not be in the future',
    () async {
      final item = await fixture.add();
      final id = await library.addViewing(item.id);

      expect(await library.updateViewing(id, Day(2020, 1, 1)), isTrue);
      expect(await library.updateViewing(id, Day(2020, 1, 1)), isFalse);
      expect(await fixture.viewingDays(item.id), [Day(2020, 1, 1)]);

      await expectLater(
        library.updateViewing(id, fixture.today.plus(1)),
        throwsInvalid({ItemField.completedOn: InvalidReason.inFuture}),
      );
      expect(await fixture.viewingDays(item.id), [Day(2020, 1, 1)]);

      await library.updateViewing(id, null);
      expect(await fixture.viewingDays(item.id), [null]);
    },
  );

  test('the last one decides when something watched was seen', () async {
    final item = await fixture.add(
      status: MediaStatus.watched,
      completedOn: Day(2020, 1, 1),
    );
    Future<Day?> lastDay() async => (await fixture.item(item.id)).lastWatchedOn;
    final first = await onlyViewing(item);

    final second = await library.addViewing(item.id);
    expect(await lastDay(), fixture.today);

    await library.updateViewing(second, Day(2019, 1, 1));
    expect(await lastDay(), Day(2020, 1, 1));

    await library.updateViewing(first, null);
    expect(await lastDay(), Day(2019, 1, 1));

    await library.removeViewing(second);
    expect(await lastDay(), isNull);
  });

  test('without any, something watched stays watched', () async {
    final item = await fixture.add(
      status: MediaStatus.watched,
      completedOn: Day(2020, 1, 1),
    );

    await library.removeViewing(await onlyViewing(item));

    final after = await fixture.item(item.id);
    expect(after.status, MediaStatus.watched);
    expect(after.lastWatchedOn, isNull);
    expect(await library.viewings(item.id), isEmpty);
  });

  test('with another status they do not matter to the last day', () async {
    final before = await fixture.add(status: MediaStatus.paused);
    fixture.wait(const Duration(days: 1));

    final id = await library.addViewing(before.id);
    await library.updateViewing(id, Day(2026, 12, 30));
    await library.removeViewing(id);

    expect((await fixture.item(before.id)).lastWatchedOn, before.lastWatchedOn);
  });

  test('every change can be undone', () async {
    final item = await fixture.add(
      status: MediaStatus.watched,
      completedOn: Day(2020, 1, 1),
    );
    final id = await onlyViewing(item);
    await library.addViewing(item.id);
    await library.updateViewing(id, Day(2021, 1, 1));
    await library.removeViewing(id);
    expect(await fixture.viewingDays(item.id), [fixture.today]);

    await library.undo();
    expect(await fixture.viewingDays(item.id), [
      Day(2021, 1, 1),
      fixture.today,
    ]);
    await library.undo();
    expect(await fixture.viewingDays(item.id), [
      Day(2020, 1, 1),
      fixture.today,
    ]);
    await library.undo();
    expect(await fixture.viewingDays(item.id), [Day(2020, 1, 1)]);
    expect((await fixture.item(item.id)).lastWatchedOn, Day(2020, 1, 1));
  });

  test('unknown and removed ones cannot be changed', () async {
    final item = await fixture.add();
    final removed = await library.addViewing(item.id);
    await library.removeViewing(removed);
    final ofDeleted = await library.addViewing(item.id);
    await library.deleteItem(item.id);

    await expectLater(library.addViewing(item.id), throwsStateError);
    for (final id in [removed, ofDeleted, 'unknown']) {
      await expectLater(library.removeViewing(id), throwsStateError);
      await expectLater(library.updateViewing(id, null), throwsStateError);
    }
  });
}
