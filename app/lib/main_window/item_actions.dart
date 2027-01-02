import 'dart:async';

import 'package:flutter/services.dart';
import 'package:movietracker/desktop/browser.dart';
import 'package:movietracker/desktop/clipboard.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/notice/notice.dart';
import 'package:movietracker/storage_problem_text.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// What the user can do with an entry, wherever they do it. Says at the bottom
/// of the window what has happened (SPEC.md §7).
class ItemActions {
  ItemActions(this._library, this._notices);

  final MediaLibrary _library;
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
