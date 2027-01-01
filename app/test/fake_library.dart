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

  /// Everything that has been given to [createItem].
  final created = <NewItem>[];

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
    final problems = validateNewItem(input, today: today);
    if (problems.isNotEmpty) throw InvalidItemException(problems);
    created.add(input);
    add(
      input.title,
      type: input.type,
      status: input.status,
      year: input.year,
      tags: input.tags,
    );
    return items.first.id;
  }

  /// Takes back what [createItem] has done.
  @override
  Future<bool> undo() async {
    if (saveError case final error?) throw error;
    if (created.isEmpty) return false;
    created.removeLast();
    items.removeAt(0);
    _changes.add(null);
    return true;
  }

  @override
  Future<String?> setting(Setting setting) async => settings[setting];

  @override
  Future<void> saveSetting(Setting setting, String? value) async {
    if (saveError case final error?) throw error;
    value == null ? settings.remove(setting) : settings[setting] = value;
  }

  @override
  Future<void> close() async => isClosed = true;

  void add(
    String title, {
    MediaType type = MediaType.movie,
    MediaStatus status = MediaStatus.watching,
    int? year,
    int? season,
    int? episode,
    int? positionSeconds,
    int? ratingTenths,
    bool favorite = false,
    String? note,
    String? link,
    Day? lastWatchedOn,
    ReleaseDate? releaseDate,
    DateTime? statusChangedAt,
    DateTime? updatedAt,
    List<String> tags = const [],
  }) {
    final now = DateTime(2026, 12, 29);
    final id = '${items.length}';
    items.insert(
      0,
      MediaItem(
        id: id,
        type: type,
        title: title,
        status: status,
        year: year,
        season: season,
        episode: episode,
        positionSeconds: positionSeconds,
        ratingTenths: ratingTenths,
        favorite: favorite,
        note: note,
        link: link,
        lastWatchedOn: lastWatchedOn,
        releaseDate: releaseDate,
        statusChangedAt: statusChangedAt ?? now,
        createdAt: now,
        updatedAt: updatedAt ?? now,
      ),
    );
    tagsOf[id] = [
      for (final name in tags)
        Tag(id: 'id of $name', name: name, createdAt: now, updatedAt: now),
    ];
    _changes.add(null);
  }

  /// Replaces the media item with this [title].
  void change(String title, MediaItem Function(MediaItem item) change) {
    final index = items.indexWhere((item) => item.title == title);
    items[index] = change(items[index]);
    _changes.add(null);
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
