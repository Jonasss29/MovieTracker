import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/new_title/date_words.dart';
import 'package:movietracker/new_title/new_title_draft.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// What is in the window for a new title while it is open (SPEC.md §5).
///
/// Keeps every field, also while the chosen status does not show it.
class NewTitleForm extends ChangeNotifier {
  NewTitleForm(NewTitleDraft draft, this._texts, {required this.today})
    : _type = draft.type,
      _status = draft.status,
      _favorite = draft.favorite,
      _tags = [...draft.tags] {
    for (final field in _fields) {
      _controllers[field] = TextEditingController(
        text: draft.texts[field] ?? _textAtFirst(field),
      );
      focusOf(field).addListener(() => _checkAfterLeaving(field));
    }
    _typedOn.addAll(draft.typedOn);
    _dates.forEach(_keepDay);
    _dateUntouched();
  }

  static const _fields = [
    ItemField.title,
    ItemField.year,
    ItemField.releaseDate,
    ItemField.season,
    ItemField.episode,
    ItemField.position,
    ItemField.rating,
    ItemField.completedOn,
    ItemField.link,
    ItemField.tags,
    ItemField.note,
    ItemField.details,
  ];

  static const _dates = [ItemField.releaseDate, ItemField.completedOn];

  final AppLocalizations _texts;

  /// The day on the clock of the library.
  final Day Function() today;

  late final _words = dateWordsOf(_texts);
  final _controllers = <ItemField, TextEditingController>{};
  final _focusNodes = {for (final field in _fields) field: FocusNode()};
  MediaType _type;
  MediaStatus _status;
  bool _favorite;
  List<String> _tags;

  /// On which day the dates were typed. They keep meaning the same when the
  /// next day begins.
  final _typedOn = <ItemField, Day>{};
  final _problems = <ItemField, InvalidReason>{};

  /// Whether it is being saved at the moment.
  bool isSaving = false;

  /// Whether the window is about to disappear. Nobody has to correct anything
  /// then.
  bool isClosing = false;

  MediaType get type => _type;
  MediaStatus get status => _status;
  bool get favorite => _favorite;
  List<String> get tags => _tags;

  /// What the window complains about in one of the [fields].
  List<InvalidField> problemsIn(List<ItemField> fields) => [
    for (final field in fields)
      if (_problems[field] case final reason?) (field: field, reason: reason),
  ];

  TextEditingController controllerOf(ItemField field) => _controllers[field]!;
  FocusNode focusOf(ItemField field) => _focusNodes[field]!;
  String textOf(ItemField field) => controllerOf(field).text;

  /// The fields that only some of the types and statuses have, in the order of
  /// the window.
  List<ItemField> get extraFields => [
    if (_type == MediaType.series &&
        !const {
          MediaStatus.watchlist,
          MediaStatus.watched,
        }.contains(_status)) ...[
      ItemField.season,
      ItemField.episode,
    ],
    ...switch (_status) {
      MediaStatus.watchlist => const [ItemField.releaseDate],
      MediaStatus.watching || MediaStatus.paused => const [ItemField.position],
      MediaStatus.awaitingEpisodes => const [
        ItemField.rating,
        ItemField.releaseDate,
      ],
      MediaStatus.watched => const [ItemField.completedOn, ItemField.rating],
      MediaStatus.dropped => const [ItemField.position, ItemField.rating],
    },
  ];

  List<ItemField> get _shownFields => [
    ItemField.title,
    ItemField.year,
    ...extraFields,
    ItemField.link,
    ItemField.tags,
    ItemField.note,
    ItemField.details,
  ];

  NewTitleDraft get draft => NewTitleDraft(
    type: _type,
    status: _status,
    favorite: _favorite,
    tags: [..._tags],
    texts: {
      for (final field in _fields)
        if (_isTouched(field)) field: textOf(field),
    },
    typedOn: {
      for (final MapEntry(key: field, value: day) in _typedOn.entries)
        if (_isTouched(field) || _shownFields.contains(field)) field: day,
    },
  );

  bool _isTouched(ItemField field) => textOf(field) != _textAtFirst(field);

  String _textAtFirst(ItemField field) => switch (field) {
    ItemField.season || ItemField.episode => '1',
    ItemField.completedOn => _texts.today,
    _ => '',
  };

  /// The day that is there at first is the one on which the field appears.
  void _dateUntouched() {
    const field = ItemField.completedOn;
    if (_shownFields.contains(field) && !_isTouched(field)) {
      _typedOn[field] = today();
    }
  }

  /// Writes a date out that would mean another one by now.
  void _keepDay(ItemField field) {
    final typedOn = _typedOn[field];
    if (typedOn == null || typedOn == today()) return;
    final meant = _writtenOut(field);
    _typedOn[field] = today();
    if (meant != null && meant != _writtenOut(field)) {
      controllerOf(field).text = meant;
    }
  }

  String? _writtenOut(ItemField field) {
    if (field == ItemField.releaseDate) {
      final date = releaseDate;
      return date == null ? null : formatReleaseDate(_texts, date);
    }
    final day = completedOn;
    return day == null ? null : formatDay(_texts, day);
  }

  set type(MediaType type) => _change(() {
    _type = type;
    // The same as for an entry (SPEC.md §2.2).
    if (!_status.isAllowedFor(type)) _status = MediaStatus.watching;
  });

  set status(MediaStatus status) => _change(() {
    _status = status;
    _dateUntouched();
  });

  set favorite(bool value) => _change(() => _favorite = value);

  /// Returns false if [name] cannot be a tag. Says why in that case.
  bool addTag(String name) {
    try {
      final cleaned = toTagName(name);
      _change(() {
        final key = cleaned.toLowerCase();
        if (!_tags.any((tag) => tag.toLowerCase() == key)) {
          _tags = [..._tags, cleaned];
        }
        controllerOf(ItemField.tags).clear();
        _problems.remove(ItemField.tags);
      });
      return true;
    } on InvalidItemException catch (error) {
      complain(error.fields);
      return false;
    }
  }

  void removeTag(String name) => _change(
    () => _tags = [
      for (final tag in _tags)
        if (tag != name) tag,
    ],
  );

  /// To be called when the text in the [field] has changed. It may not be
  /// complete yet, so nothing is wrong with it for now.
  void textChanged(ItemField field) => _change(() {
    _problems.remove(field);
    if (_dates.contains(field)) _typedOn[field] = today();
  });

  void setText(ItemField field, String text) {
    controllerOf(field).value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    textChanged(field);
  }

  void _change(VoidCallback change) {
    change();
    notifyListeners();
  }

  /// Complains about the text in the [field] as soon as the user is done with
  /// it, but not about one that is still empty.
  void _checkAfterLeaving(ItemField field) {
    final focus = focusOf(field);
    if (focus.hasFocus || isClosing) return;
    // The user has only gone to another app and will be back in the field.
    if (!(focus.enclosingScope?.hasFocus ?? false)) return;
    for (final problem in _read().problems) {
      if (problem.field == field && problem.reason != InvalidReason.missing) {
        _change(() => _problems[field] = problem.reason);
      }
    }
  }

  /// The year at the end of the title, unless the user has entered one.
  TitleYear? get yearInTitle => textOf(ItemField.year).trim().isEmpty
      ? findYear(textOf(ItemField.title), today())
      : null;

  void takeYearFromTitle() {
    final found = yearInTitle;
    if (found == null) return;
    setText(ItemField.title, found.title);
    setText(ItemField.year, '${found.year}');
  }

  /// Null if it is empty or cannot be understood.
  int? get year => _tryRead(ItemField.year, parseYear);

  /// The same, and also null if the year is not allowed.
  ReleaseDate? get releaseDate {
    final date = _tryRead(ItemField.releaseDate, _readRelease);
    return date != null && isYear(date.year, today()) ? date : null;
  }

  /// The same. Can be in the future, which is not allowed either.
  Day? get completedOn {
    final day = _tryRead(ItemField.completedOn, _readDay);
    return day != null && isYear(day.year, today()) ? day : null;
  }

  ReleaseDate? _readRelease(String text) => parseReleaseDate(
    text,
    today: _typedOn[ItemField.releaseDate] ?? today(),
    words: _words,
  );

  Day? _readDay(String text) => parseDay(
    ItemField.completedOn,
    text,
    today: _typedOn[ItemField.completedOn] ?? today(),
    words: _words,
  );

  T? _tryRead<T>(ItemField field, T? Function(String text) parse) {
    try {
      return parse(textOf(field));
    } on InvalidItemException {
      return null;
    }
  }

  /// Goes [by] steps further in a field with a number or a date, if it contains
  /// one (SPEC.md §2.5).
  void step(ItemField field, int by) {
    final isEmpty = textOf(field).trim().isEmpty;
    switch (field) {
      case ItemField.season || ItemField.episode:
        final number = int.tryParse(textOf(field)) ?? 0;
        setText(field, '${(number + by).clamp(1, 9999)}');
        // Another season begins with its first episode.
        if (field == ItemField.season) setText(ItemField.episode, '1');
      case ItemField.releaseDate:
        final month = ReleaseDate(today().year, today().month);
        final next = isEmpty
            ? month.plus(by > 0 ? by : 0)
            : releaseDate?.plus(by);
        if (next != null) setText(field, formatReleaseDate(_texts, next));
      case ItemField.completedOn:
        final next = isEmpty ? today() : completedOn?.plus(by);
        if (next == null) return;
        // Also leads back from a day in the future.
        final day = next.isAfter(today()) ? today() : next;
        if (day != completedOn) setText(field, formatDay(_texts, day));
      default:
        throw ArgumentError('Nothing to count');
    }
  }

  /// Reads all fields that are shown. Returns null if something is wrong, and
  /// shows what.
  NewItem? read() {
    final (:item, :problems) = _read();
    _problems.clear();
    if (problems.isEmpty) return item;
    complain(problems);
    return null;
  }

  ({NewItem item, List<InvalidField> problems}) _read() {
    final problems = <InvalidField>[];
    final shown = _shownFields;
    T? value<T>(ItemField field, T? Function(String text) parse) {
      if (!shown.contains(field)) return null;
      try {
        return parse(textOf(field));
      } on InvalidItemException catch (error) {
        problems.addAll(error.fields);
        return null;
      }
    }

    final tag = textOf(ItemField.tags);
    final item = NewItem(
      title: textOf(ItemField.title),
      type: _type,
      status: _status,
      year: value(ItemField.year, parseYear),
      season: value(
        ItemField.season,
        (text) => parseNumber(ItemField.season, text),
      ),
      episode: value(
        ItemField.episode,
        (text) => parseNumber(ItemField.episode, text),
      ),
      positionSeconds: value(ItemField.position, parsePosition),
      ratingTenths: value(ItemField.rating, parseRating),
      favorite: _favorite,
      note: textOf(ItemField.note),
      details: textOf(ItemField.details),
      link: textOf(ItemField.link),
      releaseDate: value(ItemField.releaseDate, _readRelease),
      completedOn: value(ItemField.completedOn, _readDay),
      // One that has not been added yet must not get lost silently.
      tags: [..._tags, if (tag.trim().isNotEmpty) tag],
    );
    problems.addAll([
      for (final problem in validateNewItem(item, today: today()))
        // The release date fills an empty year and is the one to correct then.
        if (problem.field != ItemField.year || item.year != null) problem,
    ]);
    return (item: item, problems: problems);
  }

  /// Goes to the end of the [field].
  void goTo(ItemField field) {
    focusOf(field).requestFocus();
    // On a desktop, a field selects its text when it gets the focus. Then the
    // next key would replace it.
    scheduleMicrotask(() {
      final controller = _controllers[field]!;
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
    });
  }

  /// Shows the [problems] and leads the user to the one that is highest up.
  void complain(List<InvalidField> problems) {
    _change(() {
      for (final (:field, :reason) in problems) {
        _problems[field] = reason;
      }
    });
    final wrong = {for (final (:field, reason: _) in problems) field};
    final first = _shownFields.where(wrong.contains).firstOrNull;
    if (first == null) return;
    focusOf(first).requestFocus();
    final controller = controllerOf(first);
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    );
  }

  /// Empties everything for the next title, except for type and status.
  void startAgain() {
    _change(() {
      for (final field in _fields) {
        controllerOf(field).text = _textAtFirst(field);
      }
      _typedOn.clear();
      _dateUntouched();
      _problems.clear();
      _favorite = false;
      _tags = [];
    });
    goTo(ItemField.title);
  }

  @override
  void dispose() {
    for (final field in _fields) {
      controllerOf(field).dispose();
      focusOf(field).dispose();
    }
    super.dispose();
  }
}
