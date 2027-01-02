import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/input/number_field.dart';
import 'package:movietracker/input/problem_text.dart';
import 'package:movietracker/input/tag_field.dart';
import 'package:movietracker/item_sheet/item_editor.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker/widgets/entry_field.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// The fields for the value that is open in the [editor], and below them what
/// is wrong or what the app has understood.
class OpenFields extends StatelessWidget {
  const OpenFields(
    this.editor,
    this.entry, {
    required this.knownTags,
    required this.isNarrow,
    super.key,
  });

  final ItemEditor editor;

  /// With its current values.
  final TaggedItem entry;

  /// All tags to choose from, from A to Z.
  final List<Tag> Function() knownTags;
  final bool isNarrow;

  double get _height => isNarrow ? 40 : 34;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    final problems = editor.problems;
    return Focus(
      focusNode: editor.area,
      canRequestFocus: false,
      skipTraversal: true,
      // Nothing in here makes the user leave the field.
      child: TextFieldTapRegion(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            _fields(context, texts, tokens),
            for (final problem in problems)
              ProblemText(
                problemText(
                  texts,
                  problem,
                  entered: editor.textOf(problem.field),
                  status: entry.item.status,
                  today: editor.today(),
                ),
                focus: editor.focusOf(problem.field),
              ),
            if (editor.explanation
                case (:final text, isUnderstood: final isClear)
                when problems.isEmpty)
              Text(
                text,
                style: tokens.small.copyWith(
                  color: isClear ? null : tokens.selectedDim,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _fields(
    BuildContext context,
    AppLocalizations texts,
    DesignTokens tokens,
  ) => switch (editor.value) {
    null => const SizedBox(),
    SheetValue.title => _field(
      texts.title,
      ItemField.title,
      style: tokens.titleOf(entry.item.title.characters.length),
      height: 40,
      wraps: true,
    ),
    SheetValue.year => _field(
      texts.columnYear,
      ItemField.year,
      hint: texts.columnYear,
    ),
    SheetValue.progress => _progress(context, texts),
    SheetValue.link => _field(
      texts.fieldLink,
      ItemField.link,
      hint: texts.linkFormat,
    ),
    SheetValue.note => _field(
      texts.fieldNote,
      ItemField.note,
      hint: texts.noteHint,
    ),
    SheetValue.releaseDate => _date(
      texts.columnReleaseDate,
      ItemField.releaseDate,
    ),
    SheetValue.rating => _field(
      texts.columnRating,
      ItemField.rating,
      hint: texts.ratingFormat,
    ),
    SheetValue.tags => TagField(
      key: _keyOf(ItemField.tags),
      tags: [for (final tag in entry.tags) tag.name],
      known: [for (final tag in knownTags()) tag.name],
      controller: editor.controllerOf(ItemField.tags),
      focus: editor.focusOf(ItemField.tags),
      onAdded: (name) => editor.addTag(entry, name),
      onRemoved: (name) => editor.removeTag(entry, name),
      onChanged: () => editor.textChanged(ItemField.tags),
      onSubmitted: editor.submit,
      hasProblem: _isWrong(ItemField.tags),
      isNarrow: isNarrow,
    ),
    SheetValue.lastWatched => _date(
      texts.columnLastWatched,
      ItemField.lastWatchedOn,
    ),
    SheetValue.viewing => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 130 * textScaleOf(context)),
          child: _date(texts.columnWatchedOn, ItemField.completedOn),
        ),
        SecondaryButton(
          label: texts.setWithoutDay,
          isSmall: true,
          height: _height,
          onPressed: editor.submitWithoutDay,
        ),
      ],
    ),
    SheetValue.details => CallbackShortcuts(
      bindings: {
        for (final key in [
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.numpadEnter,
        ])
          SingleActivator(key, control: true): editor.submit,
      },
      child: _field(
        texts.fieldDetails,
        ItemField.details,
        hint: texts.detailsHint,
        minLines: 4,
        maxLines: null,
      ),
    ),
  };

  Widget _progress(BuildContext context, AppLocalizations texts) =>
      LayoutBuilder(
        builder: (context, constraints) {
          const gap = 10.0;
          final fields = editor.fields;
          // As in the window for a new title.
          final width = constraints.maxWidth / textScaleOf(context);
          final columns = width >= 300
              ? 3
              : width >= 200
              ? 2
              : 1;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final field in fields)
                SizedBox(
                  width: (constraints.maxWidth - (columns - 1) * gap) / columns,
                  child: switch (field) {
                    ItemField.season => _number(texts.fieldSeason, field),
                    ItemField.episode => _number(texts.fieldEpisode, field),
                    _ => LabeledField(
                      texts.fieldPosition,
                      child: _field(
                        texts.fieldPosition,
                        field,
                        hint: texts.positionFormat,
                      ),
                    ),
                  },
                ),
            ],
          );
        },
      );

  Widget _number(String label, ItemField field) => LabeledField(
    label,
    child: NumberField(
      key: _keyOf(field),
      label: label,
      controller: editor.controllerOf(field),
      focus: editor.focusOf(field),
      onStep: (by) => editor.step(field, by),
      onChanged: () => editor.textChanged(field),
      onSubmitted: editor.submit,
      hasProblem: _isWrong(field),
      isNarrow: isNarrow,
    ),
  );

  Widget _date(String label, ItemField field) => StepKeys(
    onStep: (by) => editor.step(field, by),
    child: _field(label, field),
  );

  Widget _field(
    String label,
    ItemField field, {
    String? hint,
    TextStyle? style,
    double? height,
    int minLines = 2,
    int? maxLines = 1,
    bool wraps = false,
  }) => EntryField(
    key: _keyOf(field),
    label: label,
    hint: hint,
    controller: editor.controllerOf(field),
    focus: editor.focusOf(field),
    onChanged: () => editor.textChanged(field),
    onSubmitted: editor.submit,
    hasProblem: _isWrong(field),
    style: style,
    height: height ?? _height,
    minLines: minLines,
    maxLines: maxLines,
    wraps: wraps,
  );

  bool _isWrong(ItemField field) =>
      editor.problems.any((problem) => problem.field == field);

  /// Keeps what is typed going while the entry moves to another place, because
  /// the window has become narrower.
  Key _keyOf(ItemField field) => GlobalObjectKey(editor.focusOf(field));
}
