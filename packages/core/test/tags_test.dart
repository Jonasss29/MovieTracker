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

  Future<Tag> tag(MediaItem item, String name) async =>
      (await library.tags(item.id)).singleWhere((tag) => tag.name == name);

  test('come in the order in which they were added', () async {
    final before = await fixture.add();
    for (final name in ['thriller', 'Abend']) {
      fixture.wait(const Duration(seconds: 1));
      expect(await library.addTag(before.id, name), isTrue);
    }

    expect(await fixture.tagNames(before.id), ['thriller', 'Abend']);
    expect(
      await fixture.item(before.id),
      before.copyWith(updatedAt: fixture.now.toUtc()),
    );
  });

  test('come from A to Z if they were added together', () async {
    final item = await fixture.add(tags: ['Zu zweit', 'Ärgerlich', 'abends']);

    const expected = ['abends', 'Ärgerlich', 'Zu zweit'];
    expect(await fixture.tagNames(item.id), expected);
    final entry = (await library.watchItems().first).single;
    expect([for (final tag in entry.tags) tag.name], expected);
  });

  test('are still there after a restart', () async {
    final item = await fixture.add(tags: ['Krimi']);
    await fixture.reopen();

    expect(await fixture.tagNames(item.id), ['Krimi']);
  });

  test('exist once, no matter how they are spelled', () async {
    final first = await fixture.add(tags: ['Märchen']);
    final second = await fixture.add(title: 'Other');

    expect(await library.addTag(second.id, ' #MÄRCHEN '), isTrue);
    expect(await library.addTag(second.id, 'märchen'), isFalse);

    expect(await fixture.tagNames(second.id), ['Märchen']);
    expect((await tag(second, 'Märchen')).id, (await tag(first, 'Märchen')).id);
  });

  test('can be given to a new media item', () async {
    final item = await fixture.add(tags: ['#Krimi', 'krimi', ' am  Abend ']);

    expect(
      await fixture.tagNames(item.id),
      unorderedEquals(['Krimi', 'am Abend']),
    );
  });

  test('need a name that is not too long', () async {
    final item = await fixture.add();
    for (final (name, reason) in [
      (' # ', InvalidReason.missing),
      ('x' * 51, InvalidReason.tooLong),
    ]) {
      await expectLater(
        library.addTag(item.id, name),
        throwsInvalid({ItemField.tags: reason}),
      );
      await expectLater(
        fixture.add(title: '', tags: [name]),
        throwsInvalid({
          ItemField.title: InvalidReason.missing,
          ItemField.tags: reason,
        }),
      );
    }

    expect(await library.addTag(item.id, '🎬' * 50), isTrue);
  });

  test('can be removed and added again', () async {
    final item = await fixture.add(tags: ['Krimi']);
    final other = await fixture.add(title: 'Other', tags: ['krimi']);
    final id = (await tag(item, 'Krimi')).id;
    fixture.wait(const Duration(days: 1));

    expect(await library.removeTag(item.id, id), isTrue);
    expect(await library.removeTag(item.id, id), isFalse);
    expect(await fixture.tagNames(item.id), isEmpty);
    expect(await fixture.tagNames(other.id), ['Krimi']);
    expect((await fixture.item(item.id)).updatedAt, fixture.now.toUtc());

    expect(await library.addTag(item.id, 'KRIMI'), isTrue);
    expect((await tag(item, 'Krimi')).id, id);
  });

  test('keep their first spelling when nobody uses them', () async {
    final item = await fixture.add(tags: ['Krimi']);
    await library.removeTag(item.id, (await tag(item, 'Krimi')).id);

    await library.addTag(item.id, 'KRIMI');

    expect(await fixture.tagNames(item.id), ['Krimi']);
  });

  test('every change can be undone', () async {
    final item = await fixture.add();
    await library.addTag(item.id, 'Krimi');
    final id = (await tag(item, 'Krimi')).id;
    await library.removeTag(item.id, id);
    await library.addTag(item.id, 'Krimi');

    await library.undo();
    expect(await fixture.tagNames(item.id), isEmpty);
    await library.undo();
    expect(await fixture.tagNames(item.id), ['Krimi']);
    await library.undo();
    expect(await fixture.tagNames(item.id), isEmpty);

    // The tag was created by mistake, so its spelling does not stay.
    await library.addTag(item.id, 'KRIMI');
    expect(await fixture.tagNames(item.id), ['KRIMI']);
  });

  test('of unknown and deleted media items cannot be changed', () async {
    final item = await fixture.add(tags: ['Krimi']);
    final tagId = (await tag(item, 'Krimi')).id;
    await library.deleteItem(item.id);

    for (final id in [item.id, 'unknown']) {
      await expectLater(library.addTag(id, 'Other'), throwsStateError);
      await expectLater(library.removeTag(id, tagId), throwsStateError);
    }
  });
}
