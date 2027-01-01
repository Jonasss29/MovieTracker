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
    }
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
  InvalidField? _problem;

  /// Whether it is being saved at the moment.
  bool isSaving = false;

  MediaType get type => _type;
  MediaStatus get status => _status;
  bool get favorite => _favorite;
  List<String> get tags => _tags;

  /// The only thing that the window complains about.
  InvalidField? get problem => _problem;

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
        if (textOf(field) != _textAtFirst(field)) field: textOf(field),
    },
  );

  String _textAtFirst(ItemField field) => switch (field) {
    ItemField.season || ItemField.episode => '1',
    ItemField.completedOn => _texts.today,
    _ => '',
  };

  set type(MediaType type) => _change(() {
    _type = type;
    // The same as for an entry (SPEC.md §2.2).
    if (!_status.isAllowedFor(type)) _status = MediaStatus.watching;
  });

  set status(MediaStatus status) => _change(() => _status = status);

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
      });
      return true;
    } on InvalidItemException catch (error) {
      complain(error.fields.first);
      return false;
    }
  }

  void removeTag(String name) => _change(
    () => _tags = [
      for (final tag in _tags)
        if (tag != name) tag,
    ],
  );

  /// To be called when the user has changed a text.
  void textChanged() => _change(() {});

  void setText(ItemField field, String text) => _change(
    () => controllerOf(field).value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    ),
  );

  void _change(VoidCallback change) {
    _problem = null;
    change();
    notifyListeners();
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
  ReleaseDate? get releaseDate => _tryRead(ItemField.releaseDate, _readRelease);
  Day? get completedOn => _tryRead(ItemField.completedOn, _readDay);

  ReleaseDate? _readRelease(String text) =>
      parseReleaseDate(text, today: today(), words: _words);

  Day? _readDay(String text) =>
      parseDay(ItemField.completedOn, text, today: today(), words: _words);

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
        final date = releaseDate;
        final next = isEmpty
            ? (by > 0 ? month.next : month)
            : by > 0
            ? date?.next
            : date?.previous;
        if (next != null) setText(field, formatReleaseDate(_texts, next));
      case ItemField.completedOn:
        final day = completedOn;
        final next = isEmpty
            ? today()
            : by > 0
            ? day?.next
            : day?.previous;
        if (next != null && !next.isAfter(today())) {
          setText(field, formatDay(_texts, next));
        }
      default:
        throw ArgumentError('Nothing to count');
    }
  }

  /// Reads all fields that are shown. Returns null if something is wrong, and
  /// shows the first problem.
  NewItem? read() {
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
    if (problems.isEmpty) return item;
    complain(firstOf(problems));
    return null;
  }

  /// The one that is highest up in the window.
  InvalidField firstOf(List<InvalidField> problems) {
    final shown = _shownFields;
    return problems.reduce(
      (a, b) => shown.indexOf(b.field) < shown.indexOf(a.field) ? b : a,
    );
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

  /// Shows the [problem] and leads the user to its field.
  void complain(InvalidField problem) {
    _problem = problem;
    notifyListeners();
    final controller = _controllers[problem.field];
    if (controller == null) return;
    focusOf(problem.field).requestFocus();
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
