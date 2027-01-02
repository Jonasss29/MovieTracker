import 'dart:async';

import 'package:movietracker_core/movietracker_core.dart';
import 'package:movietracker_core/testing.dart';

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
  final _undoSteps = <({String id, void Function() undo})>[];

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
    final id = items.first.id;
    _undoSteps.add((
      id: id,
      undo: () {
        created.removeLast();
        items.removeAt(0);
      },
    ));
    return id;
  }

  MediaItem _item(String id) => items.firstWhere((item) => item.id == id);

  /// Runs a command that changes something about the item [id], unless its
  /// result says that nothing is different.
  Future<T> _save<T>(
    String id,
    T Function(MediaItem before) command, {
    bool joinPrevious = false,
  }) async {
    if (saveError case final error?) throw error;
    final before = (
      items: [...items],
      tags: {...tagsOf},
      viewings: {...viewingsOf},
    );
    final result = command(_item(id));
    if (result == false || result == null) return result;
    if (!joinPrevious || _undoSteps.lastOrNull?.id != id) {
      _undoSteps.add((
        id: id,
        undo: () {
          _replace(items, before.items);
          tagsOf
            ..clear()
            ..addAll(before.tags);
          viewingsOf
            ..clear()
            ..addAll(before.viewings);
        },
      ));
    }
    _changes.add(null);
    return result;
  }

  static void _replace<T>(List<T> list, List<T> content) => list
    ..clear()
    ..addAll(content);

  void _put(MediaItem item) =>
      items[items.indexWhere((other) => other.id == item.id)] = item;

  @override
  Future<bool> updateItem(
    String id,
    ItemEdit edit, {
    bool joinPrevious = false,
  }) => _save(id, joinPrevious: joinPrevious, (before) {
    final after = editItem(before, edit, today: today, now: _now);
    _put(after);
    return after != before;
  });

  @override
  Future<StatusChange?> setStatus(String id, MediaStatus status) =>
      _save(id, (before) {
        if (status == before.status) return null;
        final viewing = status == MediaStatus.watched
            ? _newViewing(id, today)
            : null;
        _put(
          withStatus(
            before,
            status,
            today: today,
            now: _now,
            lastCompletedOn: viewingsOf[id]?.lastOrNull?.completedOn,
          ),
        );
        return (status: status, viewingId: viewing?.id);
      });

  @override
  Future<String> addViewing(String mediaId) => _save(mediaId, (before) {
    final viewing = _newViewing(mediaId, today);
    _followViewings(before);
    return viewing.id;
  });

  @override
  Future<bool> updateViewing(
    String id,
    Day? completedOn, {
    bool joinPrevious = false,
  }) {
    final viewing = viewingsOf.values
        .expand((viewings) => viewings)
        .firstWhere((viewing) => viewing.id == id);
    return _save(viewing.mediaId, joinPrevious: joinPrevious, (before) {
      if (viewing.completedOn == completedOn) return false;
      if (completedOn != null && completedOn.isAfter(today)) {
        throw const InvalidItemException([
          (field: ItemField.completedOn, reason: InvalidReason.inFuture),
        ]);
      }
      _setViewings(before.id, [
        for (final other in viewingsOf[before.id]!)
          if (other.id == id)
            viewing.copyWith(updatedAt: _now, completedOn: () => completedOn)
          else
            other,
      ]);
      _followViewings(before);
      return true;
    });
  }

  @override
  Future<void> removeViewing(String id) => _save<bool>(
    viewingsOf.entries
        .firstWhere((entry) => entry.value.any((viewing) => viewing.id == id))
        .key,
    (before) {
      _setViewings(before.id, [
        for (final viewing in viewingsOf[before.id]!)
          if (viewing.id != id) viewing,
      ]);
      _followViewings(before);
      return true;
    },
  );

  Viewing _newViewing(String mediaId, Day day) {
    final viewing = Viewing(
      id: 'viewing ${_viewingCount++}',
      mediaId: mediaId,
      completedOn: day,
      createdAt: _now,
      updatedAt: _now,
    );
    _setViewings(mediaId, [...?viewingsOf[mediaId], viewing]);
    return viewing;
  }

  /// Oldest first, the ones without a day before all others.
  void _setViewings(String mediaId, List<Viewing> viewings) {
    int number(Viewing viewing) =>
        viewing.completedOn?.daysSince(Day(1880, 1, 1)) ?? -1;
    viewingsOf[mediaId] = [
      for (final (_, viewing)
          in viewings.indexed.toList()..sort((a, b) {
            final order = number(a.$2).compareTo(number(b.$2));
            return order != 0 ? order : a.$1.compareTo(b.$1);
          }))
        viewing,
    ];
  }

  void _followViewings(MediaItem item) {
    if (item.status != MediaStatus.watched) return;
    final day = viewingsOf[item.id]?.lastOrNull?.completedOn;
    _put(item.copyWith(lastWatchedOn: () => day));
  }

  @override
  Future<bool> addTag(String mediaId, String name) => _save(mediaId, (_) {
    final cleaned = toTagName(name);
    final key = cleaned.toLowerCase();
    final tags = tagsOf[mediaId] ?? const [];
    if (tags.any((tag) => tag.name.toLowerCase() == key)) return false;
    final known = tagsOf.values
        .expand((tags) => tags)
        .where((tag) => tag.name.toLowerCase() == key)
        .firstOrNull;
    tagsOf[mediaId] = [...tags, known ?? _newTag(cleaned)];
    return true;
  });

  @override
  Future<bool> removeTag(String mediaId, String tagId) => _save(mediaId, (_) {
    final tags = tagsOf[mediaId] ?? const <Tag>[];
    tagsOf[mediaId] = [
      for (final tag in tags)
        if (tag.id != tagId) tag,
    ];
    return tags.any((tag) => tag.id == tagId);
  });

  static Tag _newTag(String name) =>
      Tag(id: 'id of $name', name: name, createdAt: _now, updatedAt: _now);

  static final _now = DateTime(2026, 12, 29, 12);
  int _viewingCount = 0;

  /// Takes back what the commands have done, but not [add] and [change].
  @override
  Future<bool> undo() async {
    if (saveError case final error?) throw error;
    if (_undoSteps.isEmpty) return false;
    _undoSteps.removeLast().undo();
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
    tagsOf[id] = [for (final name in tags) _newTag(name)];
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
