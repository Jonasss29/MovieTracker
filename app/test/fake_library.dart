import 'dart:async';

import 'package:movietracker_core/movietracker_core.dart';

/// Stands in for the real library, whose database needs more time than the
/// clock of a widget test has. `self_test.dart` uses the real one in the
/// packaged app.
class FakeLibrary implements MediaLibrary {
  /// Every one of the [titles] is a movie with [status].
  FakeLibrary([
    Iterable<String> titles = const [],
    MediaStatus status = MediaStatus.watching,
  ]) {
    for (final title in titles) {
      add(title, status: status);
    }
  }

  /// Thrown by everything that saves.
  Object? saveError;

  /// Sent instead of the list.
  StorageException? readError;

  bool isClosed = false;

  final settings = <Setting, String>{};
  final items = <MediaItem>[];

  /// By the id of their media item.
  final tagsOf = <String, List<Tag>>{};

  @override
  Day today = Day(2026, 12, 29);

  final _changes = StreamController<void>.broadcast();

  @override
  Stream<List<TaggedItem>> watchItems() => Stream.multi((listener) {
    void send() => switch (readError) {
      null => listener.add([
        for (final item in items) TaggedItem(item, tagsOf[item.id] ?? const []),
      ]),
      final error => listener.addError(error),
    };
    listener.onCancel = _changes.stream.listen((_) => send()).cancel;
    send();
  });

  @override
  Future<String> createItem(NewItem input) async {
    if (saveError case final error?) throw error;
    final reason = input.title.trim().isEmpty
        ? InvalidReason.missing
        : input.title.length > 300
        ? InvalidReason.tooLong
        : null;
    if (reason != null) {
      throw InvalidItemException([(field: ItemField.title, reason: reason)]);
    }
    add(input.title, type: input.type, status: input.status);
    return items.first.id;
  }

  @override
  Future<String?> setting(Setting setting) async => settings[setting];

  @override
  Future<void> saveSetting(Setting setting, String value) async {
    if (saveError case final error?) throw error;
    settings[setting] = value;
  }

  @override
  Future<void> close() async => isClosed = true;

  void add(
    String title, {
    MediaType type = MediaType.movie,
    MediaStatus status = MediaStatus.watching,
  }) {
    final now = DateTime.utc(2026, 12, 29);
    items.insert(
      0,
      MediaItem(
        id: '${items.length}',
        type: type,
        title: title,
        status: status,
        statusChangedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    _changes.add(null);
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
