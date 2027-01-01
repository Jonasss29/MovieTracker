import 'dart:convert';
import 'dart:io';

import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

import 'library_fixture.dart';

void main() {
  late LibraryFixture fixture;

  setUp(() async => fixture = await LibraryFixture.create());

  test('a setting stays until it is saved again', () async {
    expect(await fixture.library.setting(Setting.window), isNull);

    await fixture.library.saveSetting(Setting.window, 'small');
    await fixture.library.saveSetting(Setting.window, 'large');
    await fixture.reopen();

    expect(await fixture.library.setting(Setting.window), 'large');
  });

  test('a removed setting leaves nothing behind in the file', () async {
    const secret = 'only to be found in this setting';
    bool isInFile() => latin1
        .decode(File(fixture.path('movietracker.db')).readAsBytesSync())
        .contains(secret);
    // So long that it needs pages of its own.
    await fixture.library.saveSetting(Setting.newTitle, '$secret ' * 1000);
    expect(isInFile(), isTrue);

    await fixture.library.saveSetting(Setting.newTitle, null);

    expect(await fixture.library.setting(Setting.newTitle), isNull);
    expect(isInFile(), isFalse);
    // There is nothing left to remove.
    await fixture.library.saveSetting(Setting.newTitle, null);
  });

  test('undo leaves settings alone', () async {
    final item = await fixture.add();
    await fixture.library.saveSetting(Setting.window, 'small');

    expect(await fixture.library.undo(), isTrue);

    expect(await fixture.library.item(item.id), isNull);
    expect(await fixture.library.setting(Setting.window), 'small');
  });
}
