import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// What the user has entered for a new title, as it was typed.
@immutable
class NewTitleDraft {
  const NewTitleDraft({
    required this.type,
    this.status = MediaStatus.watchlist,
    this.favorite = false,
    this.tags = const [],
    this.texts = const {},
    this.typedOn = const {},
  });

  /// Reads what [encode] has written. Null if it is anything else.
  static NewTitleDraft? tryDecode(String? text) {
    try {
      final map = jsonDecode(text!) as Map<String, dynamic>;
      final texts = map['texts']! as Map<String, dynamic>;
      final typedOn = map['typedOn']! as Map<String, dynamic>;
      return NewTitleDraft(
        type: MediaType.values.byName(map['type']! as String),
        status: MediaStatus.values.byName(map['status']! as String),
        favorite: map['favorite']! as bool,
        tags: [...(map['tags']! as List<dynamic>).cast<String>()],
        texts: {
          for (final MapEntry(key: name, value: text) in texts.entries)
            ItemField.values.byName(name): text as String,
        },
        typedOn: {
          for (final MapEntry(key: name, value: day) in typedOn.entries)
            ItemField.values.byName(name): Day.tryParse(day as String)!,
        },
      );
    } on Object {
      return null;
    }
  }

  final MediaType type;
  final MediaStatus status;
  final bool favorite;
  final List<String> tags;

  /// Only the fields that the user has changed. [ItemField.tags] is a tag that
  /// has been typed, but not added yet.
  final Map<ItemField, String> texts;

  /// On which day the dates were typed. Without it, nobody would know later
  /// what `yesterday` was.
  final Map<ItemField, Day> typedOn;

  /// Whether anything would be lost without it. Choosing another type or
  /// status does not count.
  bool get isFilled => favorite || tags.isNotEmpty || texts.isNotEmpty;

  String encode() => jsonEncode({
    'type': type.name,
    'status': status.name,
    'favorite': favorite,
    'tags': tags,
    'texts': {
      for (final MapEntry(key: field, value: text) in texts.entries)
        field.name: text,
    },
    'typedOn': {
      for (final MapEntry(key: field, value: day) in typedOn.entries)
        field.name: '$day',
    },
  });
}

/// Keeps what the user is typing when the app is closed (SPEC.md §12.1): a
/// [NewTitleDraft] in the database, and an open field of an entry by saving it.
class DraftKeeper {
  DraftKeeper(this._library);

  final MediaLibrary _library;

  /// Tells what is in the open window. Null if it is closed.
  NewTitleDraft? Function()? current;

  /// Saves the open field of an entry, if there is one. Null without a window.
  Future<void> Function()? leaveField;

  /// What is in the database, or will be as soon as it is written.
  String? _saved;

  /// What was in the window when the app was closed.
  Future<NewTitleDraft?> read() async => NewTitleDraft.tryDecode(
    _saved = await _library.setting(Setting.newTitle),
  );

  /// To be called before the library is closed.
  Future<void> close() async {
    try {
      await leaveField?.call();
    } finally {
      await save();
    }
  }

  /// Only the draft. To be called as soon as the system could end the app
  /// without asking.
  Future<void> save() {
    final draft = current?.call();
    return _write(draft != null && draft.isFilled ? draft.encode() : null);
  }

  /// To be called as soon as the draft is saved as a title or given up.
  Future<void> discard() async {
    try {
      await _write(null);
    } on Object {
      // Closing the app tries it again.
    }
  }

  Future<void> _write(String? text) async {
    final before = _saved;
    if (text == before) return;
    _saved = text;
    try {
      await _library.saveSetting(Setting.newTitle, text);
    } on Object {
      _saved = before;
      rethrow;
    }
  }
}
