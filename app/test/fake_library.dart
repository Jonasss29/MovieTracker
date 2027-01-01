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

  /// The list is alone in the window, as most tests are not about the entry.
  final settings = <Setting, String>{Setting.splitWide: 'false'};

  final items = <MediaItem>[];

  /// By the id of their media item.
  final tagsOf = <String, List<Tag>>{};
  final viewingsOf = <String, List<Viewing>>{};

  @override
  Day today = Day(2026, 12, 29);

  final _changes = StreamController<void>.broadcast();
  final _undoSteps = <void Function()>[];

  @override
  Stream<List<TaggedItem>> watchItems() => Stream.multi((listener) {
    void send() => switch (readError) {
      null => listener.add([
        for (final item in items)
          TaggedItem(
            item,
            tags: tagsOf[item.id] ?? const [],
            viewings: viewingsOf[item.id] ?? const [],
          ),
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
    _undoSteps.add(() {
      created.removeLast();
      items.removeAt(0);
    });
    return items.first.id;
  }

  /// Only knows the link.
  @override
  Future<bool> updateItem(
    String id,
    ItemEdit edit, {
    bool joinPrevious = false,
  }) async {
    if (saveError case final error?) throw error;
    final link = edit.link!();
    final problems = validateNewItem(
      NewItem(
        title: 'any',
        type: MediaType.movie,
        status: MediaStatus.watching,
        link: link,
      ),
      today: today,
    );
    if (problems.isNotEmpty) throw InvalidItemException(problems);
    final index = items.indexWhere((item) => item.id == id);
    final before = items[index];
    if (before.link == link) return false;
    items[index] = before.copyWith(link: () => link);
    _undoSteps.add(() => items[index] = before);
    _changes.add(null);
    return true;
  }

  /// Takes back what [createItem] and [updateItem] have done.
  @override
  Future<bool> undo() async {
    if (saveError case final error?) throw error;
    if (_undoSteps.isEmpty) return false;
    _undoSteps.removeLast()();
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
    List<Day?> watchedOn = const [],
    String? details,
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
        details: details,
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
    viewingsOf[id] = [
      for (final (index, day) in watchedOn.indexed)
        Viewing(
          id: '$index of $id',
          mediaId: id,
          completedOn: day,
          createdAt: now,
          updatedAt: now,
        ),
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
