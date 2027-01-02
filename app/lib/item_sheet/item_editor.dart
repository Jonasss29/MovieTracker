import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/input/date_input.dart';
import 'package:movietracker/input/number_field.dart';
import 'package:movietracker/main_window/item_actions.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Everything in an entry that turns into a field when the user clicks on it.
enum SheetValue {
  title,
  year,

  /// Season, episode and position, which belong together.
  progress,
  link,
  note,
  releaseDate,
  rating,
  tags,
  lastWatched,

  /// The day of one of the viewings.
  viewing,
  details,
}

/// The fields for where the user is in [item]. Empty if there is nothing to
/// enter, as for a movie that has been watched.
List<ItemField> progressFieldsOf(MediaItem item) => [
  if (item.type == MediaType.series) ...[ItemField.season, ItemField.episode],
  if (hasPosition(item.status)) ItemField.position,
];

/// Whether the line with the last day is there. While it is watched, the line
/// with the viewings says it. On the watchlist, there only is a day if it has
/// been watched before.
bool showsLastWatched(MediaItem item) => switch (item.status) {
  MediaStatus.watched => false,
  MediaStatus.watchlist => item.lastWatchedOn != null,
  _ => true,
};

/// Lets the user change an entry, one value at a time (SPEC.md §4.1). Whatever
/// is in the open field is saved as soon as they leave it.
class ItemEditor extends ChangeNotifier {
  ItemEditor(
    this._actions, {
    required this.today,
    required this.isShown,
    required this.onClosed,
  }) {
    area.addListener(_areaChanged);
  }

  static const _fields = [
    ItemField.title,
    ItemField.year,
    ItemField.season,
    ItemField.episode,
    ItemField.position,
    ItemField.link,
    ItemField.note,
    ItemField.releaseDate,
    ItemField.rating,
    ItemField.tags,
    ItemField.lastWatchedOn,
    ItemField.completedOn,
    ItemField.details,
  ];

  final ItemActions _actions;

  /// The day on the clock of the library.
  final Day Function() today;

  /// Whether the window shows the entry with this id.
  final bool Function(String id) isShown;

  /// Called when a field closes. The value that is there again should get the
  /// focus if the user has not gone on somewhere else.
  final void Function({required bool goesBack}) onClosed;

  /// Around everything that belongs to the open value.
  final area = FocusNode(canRequestFocus: false, skipTraversal: true);

  /// The one of the value that was open last.
  final valueFocus = FocusNode();

  final _controllers = {
    for (final field in _fields) field: TextEditingController(),
  };
  final _focusNodes = {for (final field in _fields) field: FocusNode()};

  _OpenValue? _open;
  ({SheetValue value, String? viewingId})? _last;
  bool _hadFocus = false;

  bool get isActive => _open != null;

  /// The id of the entry that is being changed.
  String? get entryId => _open?.entry.item.id;

  /// Which one is open.
  SheetValue? get value => _open?.value;

  /// The fields of the open value.
  List<ItemField> get fields => _open?.fields ?? const [];

  /// The one whose day is being changed.
  String? get viewingId => _open?.viewing?.id;

  TextEditingController controllerOf(ItemField field) => _controllers[field]!;
  FocusNode focusOf(ItemField field) => _focusNodes[field]!;
  String textOf(ItemField field) => controllerOf(field).text;

  /// The focus of a value that is not open at the moment.
  FocusNode? focusOfValue(SheetValue value, {String? viewingId}) =>
      _last == (value: value, viewingId: viewingId) ? valueFocus : null;

  /// What is wrong with the open fields.
  List<InvalidField> get problems => [
    for (final field in fields)
      if (_open?.problems[field] case final reason?)
        (field: field, reason: reason),
  ];

  /// What the app has understood in the open field for a date, or examples of
  /// what it understands. Null if it is not one for a date.
  ({String text, bool isUnderstood})? get explanation {
    final open = _open;
    final date = open?.date;
    if (open == null || date == null) return null;
    final text = textOf(open.fields.single);
    return (text: date.explain(text), isUnderstood: date.read(text) != null);
  }

  /// Opens the [value] of [entry]. For [SheetValue.viewing], it needs to know
  /// which [viewing].
  ///
  /// With [joinsPrevious], what the user enters is taken back together with the
  /// change before.
  void open(
    TaggedItem entry,
    SheetValue value, {
    Viewing? viewing,
    bool joinsPrevious = false,
  }) {
    unawaited(leave());
    final texts = _actions.texts;
    final item = entry.item;
    final open = _open = _OpenValue(
      entry,
      value,
      viewing: viewing,
      joinsPrevious: joinsPrevious,
      fields: switch (value) {
        SheetValue.title => const [ItemField.title],
        SheetValue.year => const [ItemField.year],
        SheetValue.progress => progressFieldsOf(item),
        SheetValue.link => const [ItemField.link],
        SheetValue.note => const [ItemField.note],
        SheetValue.releaseDate => const [ItemField.releaseDate],
        SheetValue.rating => const [ItemField.rating],
        SheetValue.tags => const [ItemField.tags],
        SheetValue.lastWatched => const [ItemField.lastWatchedOn],
        SheetValue.viewing => const [ItemField.completedOn],
        SheetValue.details => const [ItemField.details],
      },
      date: switch (value) {
        SheetValue.releaseDate => ReleaseInput(texts, today: today),
        SheetValue.lastWatched => DayInput(
          ItemField.lastWatchedOn,
          texts,
          today: today,
        ),
        SheetValue.viewing => DayInput(
          ItemField.completedOn,
          texts,
          today: today,
        ),
        _ => null,
      },
    );
    open.date?.typedOn = today();
    _last = (value: value, viewingId: viewing?.id);
    _hadFocus = false;
    for (final field in open.fields) {
      controllerOf(field).text = _savedText(open, field);
    }
    notifyListeners();
    // The field is there with the next frame.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (_open == open) _goTo(open.fields.first);
      })
      ..ensureVisualUpdate();
  }

  /// Short values are selected, because the user mostly replaces them. Longer
  /// ones go on at their end.
  void _goTo(ItemField field) {
    final controller = controllerOf(field);
    final goesOn = const {
      ItemField.title,
      ItemField.note,
      ItemField.details,
    }.contains(field);
    focusOf(field).requestFocus();
    // Flutter changes the selection as well when the field gets the focus.
    scheduleMicrotask(
      () => controller.selection = TextSelection(
        baseOffset: goesOn ? controller.text.length : 0,
        extentOffset: controller.text.length,
      ),
    );
  }

  String _savedText(_OpenValue open, ItemField field) {
    final texts = _actions.texts;
    final item = open.entry.item;
    String day(Day? day) => day == null ? '' : formatDay(texts, day);
    return switch (field) {
      ItemField.title => item.title,
      ItemField.year => '${item.year ?? ''}',
      ItemField.season => '${item.season ?? ''}',
      ItemField.episode => '${item.episode ?? ''}',
      ItemField.position => switch (item.positionSeconds) {
        null => '',
        final seconds => formatPosition(seconds),
      },
      ItemField.rating => switch (item.ratingTenths) {
        null => '',
        final tenths => formatRating(texts, tenths),
      },
      ItemField.link => item.link ?? '',
      ItemField.note => item.note ?? '',
      ItemField.details => item.details ?? '',
      ItemField.releaseDate => switch (item.releaseDate) {
        null => '',
        final date => formatReleaseDate(texts, date),
      },
      ItemField.lastWatchedOn => day(item.lastWatchedOn),
      ItemField.completedOn => day(open.viewing?.completedOn),
      _ => '',
    };
  }

  /// To be called when the user has changed the text in the [field]. It may not
  /// be complete yet, so nothing is wrong with it for now.
  void textChanged(ItemField field) {
    final open = _open;
    if (open == null) return;
    open.problems.remove(field);
    open.date?.typedOn = today();
    if (field == ItemField.position) {
      open.hasTypedPosition = true;
    } else if (open.value == SheetValue.progress && !open.hasTypedPosition) {
      _followEpisode(open);
    }
    notifyListeners();
  }

  /// The position belongs to the saved episode. It goes away with another one,
  /// as it does when that is saved (SPEC.md §2.2).
  void _followEpisode(_OpenValue open) {
    if (!open.fields.contains(ItemField.position)) return;
    final isSame = const [
      ItemField.season,
      ItemField.episode,
    ].every((field) => textOf(field).trim() == _savedText(open, field));
    controllerOf(ItemField.position).text = isSame
        ? _savedText(open, ItemField.position)
        : '';
  }

  /// Goes [by] steps further in a [field] with a number or a date.
  void step(ItemField field, int by) {
    final text = textOf(field);
    final date = _open?.date;
    final next = date == null ? stepNumber(text, by) : date.step(text, by);
    if (next == null) return;
    _setText(field, next);
    // Another season begins with its first episode.
    if (field == ItemField.season) _setText(ItemField.episode, '1');
    textChanged(field);
  }

  void _setText(ItemField field, String text) =>
      controllerOf(field).value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );

  /// Adds a viewing from today and lets the user change its day.
  Future<void> addViewing(TaggedItem entry) async {
    await leave();
    final viewing = await _actions.addViewing(entry);
    // The user may have gone on in the meantime.
    if (viewing == null || isActive || !isShown(entry.item.id)) return;
    open(entry, SheetValue.viewing, viewing: viewing, joinsPrevious: true);
  }

  /// The user does not know the day of the open viewing.
  Future<void> submitWithoutDay() {
    _setText(ItemField.completedOn, '');
    return submit();
  }

  /// Adds the tag [name] and stays open for the next one.
  Future<void> addTag(TaggedItem entry, String name) async {
    final open = _open;
    _setText(ItemField.tags, '');
    final problems = await _actions.addTag(entry, name);
    if (problems.isEmpty) return;
    if (_open != open) return _complainBelow(entry, problems.first, name);
    _setText(ItemField.tags, name);
    _complain(open!, problems);
  }

  Future<void> removeTag(TaggedItem entry, String name) async {
    final tag = entry.tags.where((tag) => tag.name == name).firstOrNull;
    if (tag != null) await _actions.removeTag(entry, tag);
  }

  /// Saves the open fields and closes them, unless something is wrong. That is
  /// what the Enter key does.
  Future<void> submit() => _finish(_open);

  /// The same, but always closes them. If something is wrong, the old value
  /// stays and the user gets to know why.
  Future<void> leave() {
    _open?.isLeft = true;
    return _finish(_open);
  }

  /// To be called when the values of [entry] have changed in another way, for
  /// example because the user has taken something back. Closes the open fields
  /// if they are not there anymore. [entry] is null if that is gone.
  void follow(TaggedItem? entry) {
    final open = _open;
    if (open == null || open.saving != null) return;
    final item = entry?.item;
    final isThere =
        item != null &&
        switch (open.value) {
          SheetValue.progress => listEquals(
            progressFieldsOf(item),
            open.fields,
          ),
          SheetValue.releaseDate => hasReleaseDate(item.status),
          SheetValue.lastWatched => showsLastWatched(item),
          SheetValue.viewing => entry!.viewings.any(
            (viewing) => viewing.id == open.viewing!.id,
          ),
          _ => true,
        };
    if (!isThere) cancel();
  }

  /// Closes the open fields without saving them.
  void cancel() {
    final open = _open;
    if (open != null && open.saving == null) _close(open, goesBack: true);
  }

  /// To be called while the entry moves to another place in the window. The
  /// field loses the focus for a moment then, but the user has not left it.
  void keepFocus() {
    final open = _open;
    final focused = fields.where((field) => focusOf(field).hasFocus);
    if (open == null || focused.isEmpty) return;
    final field = focused.first;
    _hadFocus = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_open == open) focusOf(field).requestFocus();
    });
  }

  /// The user has gone on somewhere else, for example with the Tab key.
  void _areaChanged() {
    if (area.hasFocus) {
      _hadFocus = true;
      return;
    }
    // If nothing around it has the focus either, the user has only gone to
    // another app and will be back.
    if (!_hadFocus || !(area.enclosingScope?.hasFocus ?? false)) return;
    unawaited(leave());
  }

  Future<void> _finish(_OpenValue? open) async {
    if (open == null) return;
    await (open.saving ??= _save(open));
  }

  Future<void> _save(_OpenValue open) async {
    List<InvalidField> problems;
    try {
      problems = await _store(open);
    } on InvalidItemException catch (error) {
      problems = error.fields;
    }
    open.saving = null;
    if (problems.isEmpty) return _close(open, goesBack: !open.isLeft);
    if (!open.isLeft) return _complain(open, problems);
    final problem = problems.first;
    final entered = open.entered[problem.field] ?? '';
    _close(open, goesBack: false);
    _complainBelow(open.entry, problem, entered);
  }

  void _complainBelow(TaggedItem entry, InvalidField problem, String entered) =>
      _actions.sayNotChanged(entry.item, problem, entered: entered);

  void _complain(_OpenValue open, List<InvalidField> problems) {
    if (_open != open) return;
    for (final (:field, :reason) in problems) {
      open.problems[field] = reason;
    }
    // Makes room for them.
    _actions.clearNotice();
    notifyListeners();
    final wrong = {for (final (:field, reason: _) in problems) field};
    final first = open.fields.where(wrong.contains).firstOrNull;
    if (first == null) return;
    focusOf(first).requestFocus();
  }

  void _close(_OpenValue open, {required bool goesBack}) {
    if (_open != open) return;
    _open = null;
    notifyListeners();
    onClosed(goesBack: goesBack);
  }

  /// Saves what is in the open fields. Returns what is wrong with it.
  ///
  /// Throws an [InvalidItemException] if a text cannot be understood.
  Future<List<InvalidField>> _store(_OpenValue open) async {
    final texts = _actions.texts;
    final entry = open.entry;
    final entered = open.entered = {
      for (final field in open.fields) field: textOf(field),
    };
    String saidText(String name, String? text) =>
        text == null ? texts.valueRemoved(name) : texts.valueSaved(name);
    String saidValue(String name, String? value) =>
        value == null ? texts.valueRemoved(name) : texts.valueNow(name, value);

    switch (open.value) {
      case SheetValue.title:
        final title = entered[ItemField.title]!;
        return _actions.edit(
          entry,
          ItemEdit(title: title),
          says: (item) => saidText(texts.title, item.title),
        );
      case SheetValue.year:
        final year = parseYear(entered[ItemField.year]!);
        return _actions.edit(
          entry,
          ItemEdit(year: () => year),
          says: (item) => saidValue(texts.columnYear, item.year?.toString()),
        );
      case SheetValue.progress:
        return _actions.edit(
          entry,
          _readProgress(open),
          says: (item) => progressText(texts, item),
        );
      case SheetValue.link:
        final link = entered[ItemField.link]!;
        return _actions.edit(
          entry,
          ItemEdit(link: () => link),
          says: (item) => switch (item.link) {
            null => texts.valueRemoved(texts.fieldLink),
            final link => texts.valueNow(
              texts.fieldLink,
              shorten(texts, linkHost(link)),
            ),
          },
        );
      case SheetValue.note:
        final note = entered[ItemField.note]!;
        return _actions.edit(
          entry,
          ItemEdit(note: () => note),
          says: (item) => saidText(texts.fieldNote, item.note),
        );
      case SheetValue.details:
        final details = entered[ItemField.details]!;
        return _actions.edit(
          entry,
          ItemEdit(details: () => details),
          says: (item) => saidText(texts.fieldDetails, item.details),
        );
      case SheetValue.rating:
        final rating = parseRating(entered[ItemField.rating]!);
        return _actions.edit(
          entry,
          ItemEdit(ratingTenths: () => rating),
          says: (item) =>
              saidValue(texts.columnRating, switch (item.ratingTenths) {
                null => null,
                final tenths => formatRating(texts, tenths),
              }),
        );
      case SheetValue.releaseDate:
        final input = open.date! as ReleaseInput;
        final date = input.parse(entered[ItemField.releaseDate]!);
        return _actions.edit(
          entry,
          ItemEdit(releaseDate: () => date),
          says: (item) =>
              saidValue(texts.columnReleaseDate, switch (item.releaseDate) {
                null => null,
                final date when date.isReleasedOn(today()) =>
                  texts.alreadyReleased(formatReleaseDate(texts, date)),
                final date => formatReleaseDate(texts, date),
              }),
        );
      case SheetValue.lastWatched:
        final input = open.date! as DayInput;
        final day = input.parse(entered[ItemField.lastWatchedOn]!);
        return _actions.edit(
          entry,
          ItemEdit(lastWatchedOn: () => day),
          says: (item) => switch (item.lastWatchedOn) {
            null => texts.dayRemoved,
            final day => texts.valueNow(
              texts.columnLastWatched,
              formatDay(texts, day),
            ),
          },
        );
      case SheetValue.viewing:
        final input = open.date! as DayInput;
        final day = input.parse(entered[ItemField.completedOn]!);
        return _actions.changeViewing(
          entry,
          open.viewing!,
          day,
          joinPrevious: open.joinsPrevious,
        );
      case SheetValue.tags:
        final name = entered[ItemField.tags]!;
        return name.trim().isEmpty ? const [] : _actions.addTag(entry, name);
    }
  }

  ItemEdit _readProgress(_OpenValue open) {
    final problems = <InvalidField>[];
    T? read<T>(ItemField field, T? Function(String text) parse) {
      if (!open.fields.contains(field)) return null;
      try {
        return parse(open.entered[field]!);
      } on InvalidItemException catch (error) {
        problems.addAll(error.fields);
        return null;
      }
    }

    int? number(ItemField field) {
      final number = read(field, (text) => parseNumber(field, text));
      // Once the episode is known, it can only be another one.
      if (number == null &&
          _savedText(open, field).isNotEmpty &&
          open.fields.contains(field) &&
          open.entered[field]!.trim().isEmpty) {
        problems.add((field: field, reason: InvalidReason.missing));
      }
      return number;
    }

    final season = number(ItemField.season);
    final episode = number(ItemField.episode);
    final position = read(ItemField.position, parsePosition);
    if (problems.isNotEmpty) throw InvalidItemException(problems);
    return ItemEdit(
      season: season,
      episode: episode,
      positionSeconds: open.fields.contains(ItemField.position)
          ? () => position
          : null,
    );
  }

  @override
  void dispose() {
    area
      ..removeListener(_areaChanged)
      ..dispose();
    valueFocus.dispose();
    for (final field in _fields) {
      controllerOf(field).dispose();
      focusOf(field).dispose();
    }
    super.dispose();
  }
}

/// A value while the user is changing it.
class _OpenValue {
  _OpenValue(
    this.entry,
    this.value, {
    required this.fields,
    required this.date,
    required this.viewing,
    required this.joinsPrevious,
  });

  /// As it was when the value was opened.
  final TaggedItem entry;
  final SheetValue value;
  final List<ItemField> fields;

  /// Only for a date.
  final DateInput? date;
  final Viewing? viewing;
  final bool joinsPrevious;

  final problems = <ItemField, InvalidReason>{};

  /// The texts that are being saved.
  Map<ItemField, String> entered = const {};

  /// Completes as soon as they are. Null before and if something was wrong.
  Future<void>? saving;

  /// Whether the user has gone on somewhere else.
  bool isLeft = false;
  bool hasTypedPosition = false;
}
