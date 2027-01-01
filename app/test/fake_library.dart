import 'dart:async';

import 'package:movietracker_core/movietracker_core.dart';

/// Stands in for the real library, whose database needs more time than the
/// clock of a widget test has. `self_test.dart` uses the real one in the
/// packaged app.
class FakeLibrary implements MediaLibrary {
  FakeLibrary([Iterable<String> titles = const []]) {
    titles.forEach(_add);
  }

  /// Thrown by everything that saves.
  Object? saveError;

  /// Sent instead of the list.
  StorageException? readError;

  bool isClosed = false;

  final items = <MediaItem>[];
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<List<MediaItem>> watchItems() => Stream.multi((listener) {
    void send() => switch (readError) {
      null => listener.add([...items]),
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
    _add(input.title, type: input.type, status: input.status);
    _changes.add(null);
    return items.first.id;
  }

  @override
  Future<void> close() async => isClosed = true;

  void _add(
    String title, {
    MediaType type = MediaType.movie,
    MediaStatus status = MediaStatus.watchlist,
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
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
