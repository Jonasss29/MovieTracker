import 'dart:async';

import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

import 'library_fixture.dart';

void main() {
  late LibraryFixture fixture;
  late StreamIterator<List<MediaItem>> lists;

  Future<List<String>> nextTitles() async {
    expect(await lists.moveNext(), isTrue);
    return [for (final item in lists.current) item.title];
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
