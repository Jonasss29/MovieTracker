import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/item_sheet/browser_question.dart';
import 'package:movietracker/item_sheet/item_editor.dart';
import 'package:movietracker/item_sheet/open_fields.dart';
import 'package:movietracker/item_sheet/value_button.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// What the user can do with the link of an entry.
typedef LinkActions = ({
  VoidCallback onCopy,
  VoidCallback onPaste,
  VoidCallback onOpen,

  /// Answers the [BrowserQuestion].
  VoidCallback onConfirm,
  VoidCallback onCancel,
});

/// Where the user is in the movie or series, and the link to go on with
/// (SPEC.md §4.1).
class ProgressBox extends StatelessWidget {
  const ProgressBox(
    this.entry, {
    required this.editor,
    required this.knownTags,
    required this.isNarrow,
    required this.color,
    required this.link,
    required this.isAsking,
    super.key,
  });

  final TaggedItem entry;
  final ItemEditor editor;

  /// See [OpenFields.knownTags].
  final List<Tag> Function() knownTags;
  final bool isNarrow;
  final Color color;
  final LinkActions link;

  /// Whether the browser has to be explained first.
  final bool isAsking;

  MediaItem get item => entry.item;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            _progress(texts, tokens),
            _host(texts, tokens),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: _buttons(texts),
            ),
            if (isAsking)
              BrowserQuestion(
                isNarrow: isNarrow,
                onOpen: link.onConfirm,
                onCancel: link.onCancel,
              ),
          ],
        ),
      ),
    );
  }

  Widget _progress(AppLocalizations texts, DesignTokens tokens) {
    final text = progressText(texts, item);
    return _value(
      SheetValue.progress,
      label: [texts.columnProgress, text].join(', '),
      isFixed: progressFieldsOf(item).isEmpty,
      child: Text(text, style: tokens.heading),
    );
  }

  /// Only the name of the computer. Nobody has to read the rest over the
  /// shoulder of the user.
  Widget _host(AppLocalizations texts, DesignTokens tokens) {
    final link = item.link;
    final host = link == null ? texts.withoutLink : linkHost(link);
    final value = _value(
      SheetValue.link,
      label: link == null ? host : [texts.fieldLink, host].join(', '),
      child: Text(host, style: tokens.body.copyWith(color: tokens.selectedDim)),
    );
    return link == null || editor.value == SheetValue.link
        ? value
        : Tooltip(
            message: shorten(texts, link, length: 500),
            constraints: const BoxConstraints(maxWidth: 480),
            excludeFromSemantics: true,
            child: value,
          );
  }

  Widget _value(
    SheetValue value, {
    required String label,
    required Widget child,
    bool isFixed = false,
  }) => editor.value == value
      ? OpenFields(editor, entry, knownTags: knownTags, isNarrow: isNarrow)
      : isFixed
      ? Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: child)
      // Its text is in line with the buttons below.
      : Transform.translate(
          offset: const Offset(-ValueButton.inset, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: ValueButton(
              label: label,
              focus: editor.focusOfValue(value),
              height: isNarrow ? 36 : 28,
              onPressed: () => editor.open(entry, value),
              child: child,
            ),
          ),
        );

  Widget _buttons(AppLocalizations texts) {
    final height = isNarrow ? 40.0 : 30.0;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (item.link != null)
          PrimaryButton(
            label: texts.copyLink,
            tooltip: texts.copyLinkHint,
            glyph: Glyph.copy,
            isSmall: true,
            height: height,
            onPressed: link.onCopy,
          ),
        SecondaryButton(
          label: texts.paste,
          tooltip: item.link == null
              ? texts.pasteLinkHint
              : texts.replaceLinkHint,
          glyph: Glyph.paste,
          isSmall: true,
          height: height,
          onPressed: link.onPaste,
        ),
        if (item.link != null)
          SecondaryButton(
            label: texts.openLink,
            tooltip: texts.openLinkHint,
            glyph: Glyph.open,
            isSmall: true,
            height: height,
            onPressed: link.onOpen,
          ),
      ],
    );
  }
}
