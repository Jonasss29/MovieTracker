import 'dart:async';

import 'package:flutter/services.dart';
import 'package:movietracker/desktop/browser.dart';
import 'package:movietracker/desktop/clipboard.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/input/problem_text.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/main_window_state.dart';
import 'package:movietracker/notice/notice.dart';
import 'package:movietracker/storage_problem_text.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// What the user can do with an entry, wherever they do it. Says at the bottom
/// of the window what has happened (SPEC.md §7).
class ItemActions {
  ItemActions(this._library, this._state, this._notices);

  final MediaLibrary _library;
  final MainWindowState _state;
  final NoticeBoard _notices;

  /// To be set before anything else is used.
  late AppLocalizations texts;

  bool _isUndoing = false;

  Future<void> undo() async {
    if (_isUndoing) return;
    _isUndoing = true;
    try {
      final hasUndone = await _library.undo();
      _notices.show(Notice(hasUndone ? texts.undone : texts.nothingToUndo));
    } on Object catch (error) {
      showProblem(texts.notUndone(errorText(texts, error)), retry: undo);
    } finally {
      _isUndoing = false;
    }
  }

  NoticeAction get undoAction => (
    label: texts.undo,
    keys: texts.undoKeys,
    onPressed: () => unawaited(undo()),
  );

  void showProblem(String text, {required Future<void> Function() retry}) =>
      _notices.show(
        Notice(
          text,
          isProblem: true,
          action: (
            label: texts.retry,
            keys: null,
            onPressed: () => unawaited(retry()),
          ),
        ),
      );

  void clearNotice() => _notices.clear();

  /// Runs [command], which changes something about [entry], and says what is
  /// different now. Only completes when the list has the new values.
  ///
  /// Returns what is wrong with a new value. If it could not be saved for
  /// another reason, the user can try again.
  Future<List<InvalidField>> _change(
    TaggedItem entry,
    Future<bool> Function() command, {
    required String Function(MediaItem item) says,
  }) async {
    final id = entry.item.id;
    final before = _state.entryWith(id) ?? entry;
    try {
      if (!await command()) return const [];
    } on InvalidItemException catch (error) {
      return error.fields;
    } on Object catch (error) {
      showProblem(
        texts.changeNotSaved(errorText(texts, error)),
        retry: () => _changeNow(entry, command, says: says),
      );
      return const [];
    }
    await _state.changeOf(before);
    final item = (_state.entryWith(id) ?? entry).item;
    _notices.show(
      Notice(
        texts.itemChanged(shorten(texts, item.title), says(item)),
        action: undoAction,
      ),
    );
    return const [];
  }

  /// The same where there is no field to say what is wrong.
  Future<void> _changeNow(
    TaggedItem entry,
    Future<bool> Function() command, {
    required String Function(MediaItem item) says,
  }) async {
    final problems = await _change(entry, command, says: says);
    if (problems.isNotEmpty) sayNotChanged(entry.item, problems.first);
  }

  /// [entered] is what the user has typed.
  void sayNotChanged(
    MediaItem item,
    InvalidField problem, {
    String entered = '',
  }) => _notices.show(
    Notice(
      texts.itemNotChanged(
        shorten(texts, item.title),
        problemText(
          texts,
          problem,
          entered: entered,
          status: item.status,
          today: _library.today,
        ),
      ),
    ),
  );

  /// Returns what is wrong with the new values.
  Future<List<InvalidField>> edit(
    TaggedItem entry,
    ItemEdit edit, {
    required String Function(MediaItem item) says,
  }) => _change(
    entry,
    () => _library.updateItem(entry.item.id, edit),
    says: says,
  );

  Future<void> setStatus(TaggedItem entry, MediaStatus status) => _changeNow(
    entry,
    () async => await _library.setStatus(entry.item.id, status) != null,
    says: (item) => statusText(texts, item.status),
  );

  Future<void> setType(TaggedItem entry, MediaType type) => _changeNow(
    entry,
    () => _library.updateItem(entry.item.id, ItemEdit(type: type)),
    says: (item) => texts.typeNow(typeText(texts, item.type)),
  );

  Future<void> toggleFavorite(TaggedItem entry) {
    final favorite = !entry.item.favorite;
    return _changeNow(
      entry,
      () => _library.updateItem(entry.item.id, ItemEdit(favorite: favorite)),
      says: (_) => favorite ? texts.nowFavorite : texts.noFavorite,
    );
  }

  /// Removes the hint that something has been released.
  Future<void> hideRelease(TaggedItem entry) => _changeNow(
    entry,
    () => _library.updateItem(
      entry.item.id,
      const ItemEdit(releaseHintHidden: true),
    ),
    says: (_) => texts.releaseHidden,
  );

  /// Returns what is wrong with the [name].
  Future<List<InvalidField>> addTag(TaggedItem entry, String name) async {
    final String cleaned;
    try {
      cleaned = toTagName(name);
    } on InvalidItemException catch (error) {
      return error.fields;
    }
    return _change(
      entry,
      () => _library.addTag(entry.item.id, cleaned),
      says: (_) => texts.tagAdded(cleaned),
    );
  }

  Future<void> removeTag(TaggedItem entry, Tag tag) => _changeNow(
    entry,
    () => _library.removeTag(entry.item.id, tag.id),
    says: (_) => texts.tagRemoved(tag.name),
  );

  /// Returns the new viewing, which is from today. Null if it could not be
  /// saved.
  Future<Viewing?> addViewing(TaggedItem entry) async {
    String? id;
    await _changeNow(entry, () async {
      id = await _library.addViewing(entry.item.id);
      return true;
    }, says: (_) => _viewingText(_library.today));
    return _state
        .entryWith(entry.item.id)
        ?.viewings
        .where((viewing) => viewing.id == id)
        .firstOrNull;
  }

  /// Returns what is wrong with the day.
  ///
  /// With [joinPrevious], it is taken back together with the change before.
  Future<List<InvalidField>> changeViewing(
    TaggedItem entry,
    Viewing viewing,
    Day? completedOn, {
    bool joinPrevious = false,
  }) => _change(
    entry,
    () => _library.updateViewing(
      viewing.id,
      completedOn,
      joinPrevious: joinPrevious,
    ),
    says: (_) => _viewingText(completedOn),
  );

  Future<void> removeViewing(TaggedItem entry, Viewing viewing) =>
      _changeNow(entry, () async {
        await _library.removeViewing(viewing.id);
        return true;
      }, says: (_) => texts.viewingRemoved);

  String _viewingText(Day? day) => day == null
      ? texts.viewingWithoutDay
      : texts.viewingOn(formatDay(texts, day));

  Future<void> copyLink(MediaItem item) async {
    final link = item.link;
    if (link == null) return _notices.show(Notice(texts.noLink));
    if (!await copyProtected(link)) {
      return showProblem(texts.linkNotCopied, retry: () => copyLink(item));
    }
    _notices.show(Notice(texts.linkCopied(shorten(texts, item.title))));
  }

  Future<void> pasteLink(MediaItem item) async {
    final link = await readLink();
    if (link != null) await _saveLink(item, link);
  }

  /// The link in the clipboard. If there is none, the user gets to know and the
  /// result is null.
  Future<String?> readLink() async {
    String? link;
    var problem = texts.noLinkInClipboard;
    try {
      link = (await readClipboard())?.trim();
    } on PlatformException {
      problem = texts.clipboardNotRead;
    }
    if (link != null && isLink(link)) return link;
    _notices.show(Notice(problem));
    return null;
  }

  Future<void> _saveLink(MediaItem item, String link) async {
    final title = shorten(texts, item.title);
    final bool hasChanged;
    try {
      hasChanged = await _library.updateItem(
        item.id,
        ItemEdit(link: () => link),
      );
    } on InvalidItemException {
      // Anything else has been checked before.
      return _notices.show(Notice(texts.linkTooLong));
    } on Object catch (error) {
      return showProblem(
        texts.linkNotSaved(errorText(texts, error)),
        retry: () => _saveLink(item, link),
      );
    }
    _notices.show(
      hasChanged
          ? Notice(
              texts.linkSaved(title, shorten(texts, linkHost(link))),
              action: undoAction,
            )
          : Notice(texts.linkAlreadySaved(title)),
    );
  }

  Future<void> openLink(MediaItem item) async {
    final link = item.link;
    if (link == null) return;
    _notices.clear();
    if (await openInBrowser(link)) return;
    _notices.show(
      Notice(
        texts.linkNotOpened,
        isProblem: true,
        action: (
          label: texts.copyLinkInstead,
          keys: null,
          onPressed: () => unawaited(copyLink(item)),
        ),
      ),
    );
  }
}
