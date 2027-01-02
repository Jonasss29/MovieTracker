import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/item_sheet/item_editor.dart';
import 'package:movietracker/item_sheet/open_fields.dart';
import 'package:movietracker/item_sheet/value_button.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/item_actions.dart';
import 'package:movietracker/main_window/media_tab.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker/widgets/choice_menu.dart';
import 'package:movietracker/widgets/pressable.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// The values of an entry, line by line. Empty ones are there as well if the
/// user can fill them in (SPEC.md §4.1).
class ItemValues extends StatelessWidget {
  const ItemValues(
    this.entry, {
    required this.editor,
    required this.actions,
    required this.knownTags,
    required this.today,
    required this.isNarrow,
    super.key,
  });

  final TaggedItem entry;
  final ItemEditor editor;
  final ItemActions actions;

  /// See [OpenFields.knownTags].
  final List<Tag> Function() knownTags;
  final Day today;
  final bool isNarrow;

  double get _valueHeight => isNarrow ? 36 : 28;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final TaggedItem(:item, :tags) = entry;
    final status = item.status;
    final releaseDate = item.releaseDate;
    final lastWatched = item.lastWatchedOn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _textLine(
          context,
          SheetValue.note,
          texts.fieldNote,
          item.note,
          empty: texts.addValue,
        ),
        _choiceLine(
          context,
          texts.columnStatus,
          selected: status,
          label: statusText(texts, status),
          choices: statusChoices(texts, item.type),
          onSelected: (status) => actions.setStatus(entry, status),
        ),
        if (hasReleaseDate(status))
          _textLine(
            context,
            SheetValue.releaseDate,
            releaseDate != null && releaseDate.isReleasedOn(today)
                ? texts.releasedOn
                : status == MediaStatus.awaitingEpisodes
                ? texts.fieldContinues
                : texts.fieldReleased,
            releaseDate == null ? null : formatReleaseDate(texts, releaseDate),
            empty: texts.addReleaseDate,
          ),
        _textLine(
          context,
          SheetValue.rating,
          texts.columnRating,
          switch (item.ratingTenths) {
            null => null,
            final tenths => formatRating(texts, tenths),
          },
          empty: texts.addValue,
        ),
        _valueLine(
          context,
          SheetValue.tags,
          texts.columnTags,
          tags.isEmpty ? null : [for (final tag in tags) tag.name].join(', '),
          empty: texts.addValue,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in tags) _Chip(child: _ChipText(tag.name)),
            ],
          ),
        ),
        if (showsLastWatched(item))
          _textLine(
            context,
            SheetValue.lastWatched,
            texts.lastWatched,
            lastWatched == null ? null : formatDay(texts, lastWatched),
            detail: lastWatched == null
                ? null
                : formatAgo(texts, lastWatched, today),
            empty: texts.addDay,
          ),
        _line(
          context,
          status == MediaStatus.watched ? texts.statusWatched : texts.viewings,
          _viewings(context),
          isNameRead: true,
        ),
        _choiceLine(
          context,
          texts.fieldType,
          selected: item.type,
          label: typeText(texts, item.type),
          choices: [
            for (final type in MediaType.values)
              (value: type, label: typeText(texts, type), detail: null),
          ],
          onSelected: (type) => actions.setType(entry, type),
        ),
        _textLine(
          context,
          SheetValue.details,
          texts.fieldDetails,
          item.details,
          empty: texts.addValue,
        ),
      ],
    );
  }

  /// The name is as wide in every line, so that all values are below each
  /// other.
  Widget _line(
    BuildContext context,
    String name,
    Widget value, {
    bool isOpen = false,
    bool isNameRead = false,
  }) {
    final tokens = DesignTokens.of(context);
    return Padding(
      // A field is higher than a value. The lines below stay where they are.
      padding: EdgeInsets.symmetric(
        vertical: isOpen
            ? 0
            : isNarrow
            ? 2
            : 3,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 10 - ValueButton.inset,
        children: [
          SizedBox(
            width: 80 * textScaleOf(context),
            // Most values bring their name along.
            child: ExcludeSemantics(
              excluding: !isNameRead,
              child: Text(
                name,
                style: tokens.small.copyWith(color: tokens.selectedDim),
              ),
            ),
          ),
          Expanded(child: value),
        ],
      ),
    );
  }

  /// A value that turns into fields. [written] is null if it is not known.
  Widget _valueLine(
    BuildContext context,
    SheetValue value,
    String name,
    String? written, {
    required String empty,
    required Widget child,
  }) {
    final tokens = DesignTokens.of(context);
    final isOpen = editor.value == value;
    return _line(
      context,
      name,
      isOpen: isOpen,
      isOpen
          ? OpenFields(editor, entry, knownTags: knownTags, isNarrow: isNarrow)
          : Align(
              alignment: Alignment.centerLeft,
              child: ValueButton(
                label: [name, written ?? empty].join(', '),
                focus: editor.focusOfValue(value),
                height: _valueHeight,
                onPressed: () => editor.open(entry, value),
                child: written == null
                    ? Text(
                        empty,
                        style: tokens.body.copyWith(color: tokens.selectedDim),
                      )
                    : child,
              ),
            ),
    );
  }

  Widget _textLine(
    BuildContext context,
    SheetValue value,
    String name,
    String? written, {
    required String empty,
    String? detail,
  }) {
    final tokens = DesignTokens.of(context);
    return _valueLine(
      context,
      value,
      name,
      written == null ? null : [written, ?detail].join(', '),
      empty: empty,
      child: Text.rich(
        TextSpan(
          text: written,
          children: [
            if (detail != null) ...[
              const TextSpan(text: '  '),
              TextSpan(
                text: detail,
                style: tokens.small.copyWith(color: tokens.selectedDim),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// A value with only a few choices, which appear at once.
  Widget _choiceLine<T extends Object>(
    BuildContext context,
    String name, {
    required T selected,
    required String label,
    required List<Choice<T>> choices,
    required Future<void> Function(T value) onSelected,
  }) => _line(
    context,
    name,
    Align(
      alignment: Alignment.centerLeft,
      child: Builder(
        builder: (context) => ValueButton(
          label: [name, label].join(', '),
          height: _valueHeight,
          onPressed: () => unawaited(() async {
            final choice = await showChoices(
              context,
              choices: choices,
              selected: selected,
            );
            if (choice != null) await onSelected(choice);
          }()),
          child: Text(label),
        ),
      ),
    ),
  );

  /// The newest one comes first.
  Widget _viewings(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final isOpen = editor.value == SheetValue.viewing;
    return Padding(
      padding: const EdgeInsets.only(left: ValueButton.inset),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final viewing in entry.viewings.reversed)
            if (isOpen && editor.viewingId == viewing.id)
              OpenFields(
                editor,
                entry,
                knownTags: knownTags,
                isNarrow: isNarrow,
              )
            else
              _viewing(context, texts, viewing),
          SecondaryButton(
            label: texts.addViewing,
            tooltip: texts.addViewingHint,
            glyph: Glyph.plus,
            isSmall: true,
            height: _valueHeight,
            onPressed: () => unawaited(editor.addViewing(entry)),
          ),
        ],
      ),
    );
  }

  Widget _viewing(
    BuildContext context,
    AppLocalizations texts,
    Viewing viewing,
  ) {
    final tokens = DesignTokens.of(context);
    final day = switch (viewing.completedOn) {
      null => texts.withoutDay,
      final day => formatDay(texts, day),
    };
    final minSize = boxHeight(context, _valueHeight);
    return _Chip(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Pressable(
              label: texts.changeViewing(day),
              focus: editor.focusOfValue(
                SheetValue.viewing,
                viewingId: viewing.id,
              ),
              ringDistance: -1,
              shrinks: false,
              onPressed: () =>
                  editor.open(entry, SheetValue.viewing, viewing: viewing),
              builder: (context, {required isHovered}) => Container(
                constraints: BoxConstraints(minHeight: minSize),
                padding: const EdgeInsets.only(left: 11, right: 4),
                child: Align(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    day,
                    style: tokens.small.copyWith(
                      decoration: isHovered ? TextDecoration.underline : null,
                      decorationColor: tokens.text,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Pressable(
            label: [texts.removeViewing, day].join(', '),
            tooltip: texts.removeViewing,
            ringDistance: -2,
            onPressed: () => unawaited(actions.removeViewing(entry, viewing)),
            builder: (context, {required isHovered}) => SizedBox.square(
              dimension: _valueHeight * symbolScaleOf(context),
              child: Center(
                child: GlyphView(
                  Glyph.close,
                  color: isHovered ? tokens.text : tokens.selectedDim,
                  size: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: DesignTokens.of(context).raised,
      shape: const StadiumBorder(),
    ),
    child: child,
  );
}

class _ChipText extends StatelessWidget {
  const _ChipText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 1),
    child: Text(text, style: DesignTokens.of(context).small),
  );
}
