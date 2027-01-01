import 'dart:async';

import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

import 'entries.dart';
import 'library_fixture.dart';

void main() {
  late LibraryFixture fixture;
  late StreamIterator<List<TaggedItem>> lists;

  Future<List<String>> nextTitles() async {
    expect(await lists.moveNext(), isTrue);
    return titles(lists.current);
  }

  setUp(() async {
    fixture = await LibraryFixture.create();
    lists = StreamIterator(fixture.library.watchItems());
    addTearDown(() => lists.cancel());
  });

  test('sends the list after every change, the newest first', () async {
    expect(await nextTitles(), isEmpty);

    final first = await fixture.add(title: 'First');
    expect(await nextTitles(), ['First']);

    fixture.wait(const Duration(seconds: 1));
    await fixture.add(title: 'Second');
    expect(await nextTitles(), ['Second', 'First']);

    await fixture.library.updateItem(first.id, const ItemEdit(title: 'Other'));
    expect(await nextTitles(), ['Second', 'Other']);

    await fixture.library.deleteItem(first.id);
    expect(await nextTitles(), ['Second']);

    await fixture.library.undo();
    expect(await nextTitles(), ['Second', 'Other']);
  });

  test('sends the list when only viewings or tags have changed', () async {
    expect(await nextTitles(), isEmpty);
    final item = await fixture.add(title: 'First');
    expect(await nextTitles(), ['First']);

    await fixture.library.addViewing(item.id);
    expect(await nextTitles(), ['First']);
    await fixture.library.addTag(item.id, 'Krimi');
    expect(await nextTitles(), ['First']);
    expect(lists.current.single.tags.single.name, 'Krimi');
    expect(lists.current.single.viewings.single.completedOn, fixture.today);
  });

  test('the list after every change is the same as if read again', () async {
    Future<void> expectTheSame() async {
      expect(await lists.moveNext(), isTrue);
      final again = await fixture.library.watchItems().first;
      List<Object?> parts(List<TaggedItem> entries) => [
        for (final TaggedItem(:item, :tags, :viewings) in entries)
          (
            item,
            [for (final tag in tags) tag.name].join('|'),
            [for (final viewing in viewings) viewing.completedOn].join('|'),
          ),
      ];
      expect(parts(lists.current), parts(again));
    }

    await expectTheSame();
    final ids = <String>[];
    for (var i = 0; i < 4; i++) {
      // Some at the same time, so that the id decides about their order.
      if (i.isEven) fixture.wait(const Duration(seconds: 1));
      final item = await fixture.add(title: '$i', tags: ['b', 'a', 'c$i']);
      ids.add(item.id);
      await expectTheSame();
    }
    final library = fixture.library;
    final tag = (await library.tags(ids[1])).first;
    for (final change in <Future<Object?> Function()>[
      () => library.updateItem(ids[2], const ItemEdit(title: 'Other')),
      () => library.addTag(ids[0], 'A first one'),
      () => library.removeTag(ids[1], tag.id),
      () => library.takeNextStep(ids[3]),
      () => library.addViewing(ids[3]),
      () => library.addViewing(ids[0]),
      () => library.deleteItem(ids[1]),
      () => library.deleteItem(ids[3]),
      library.undo,
      library.undo,
      library.undo,
      library.undo,
    ]) {
      await change();
      await expectTheSame();
    }
  });

  test('sends nothing if nothing has changed', () async {
    expect(await nextTitles(), isEmpty);
    final item = await fixture.add(title: 'First');
    expect(await nextTitles(), ['First']);

    await fixture.library.updateItem(item.id, const ItemEdit(title: 'First'));
    await fixture.library.updateItem(item.id, const ItemEdit(title: 'Other'));

    expect(await nextTitles(), ['Other']);
  });

  test('goes on after the data have been encrypted', () async {
    expect(await nextTitles(), isEmpty);
    await fixture.add(title: 'First');
    expect(await nextTitles(), ['First']);

    await fixture.library.encrypt(
      Protection(Password('p'), RecoveryKey.generate(), cost: cheap),
    );
    fixture.wait(const Duration(seconds: 1));
    await fixture.add(title: 'Second');

    expect(await nextTitles(), ['Second', 'First']);
  });

  test('ends when the library is closed', () async {
    expect(await nextTitles(), isEmpty);

    await fixture.library.close();

    expect(await lists.moveNext(), isFalse);
  });
}
