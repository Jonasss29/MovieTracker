import 'dart:io';

import 'package:movietracker_core/movietracker_core.dart';
import 'package:test/test.dart';

import '../tool/sample_data.dart';

void main() {
  test('the sample data have every type and status', () async {
    final temp = Directory.systemTemp.createTempSync('movietracker-test-');
    addTearDown(() => temp.deleteSync(recursive: true));
    final folder = DataFolder.open(temp.path);
    addTearDown(folder.close);
    final end = DateTime(2026, 12, 29, 12);

    await addSampleData(folder, 60, end);

    final library = await MediaLibrary.open(folder, appVersion: '0');
    addTearDown(library.close);
    final entries = await library.watchItems().first;
    final items = [for (final entry in entries) entry.item];
    expect(items, hasLength(60));
    expect({for (final item in items) item.type}, MediaType.values.toSet());
    expect({for (final item in items) item.status}, MediaStatus.values.toSet());
    expect(items.first.createdAt.toLocal(), end);
    expect(usedTags(entries), hasLength(greaterThan(5)));
  });
}
