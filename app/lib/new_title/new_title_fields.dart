import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/media_tab.dart';
import 'package:movietracker/new_title/new_title_form.dart';
import 'package:movietracker/new_title/problem_text.dart';
import 'package:movietracker/new_title/tag_field.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker/widgets/choice_button.dart';
import 'package:movietracker/widgets/entry_field.dart';
import 'package:movietracker/widgets/segment_switch.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Everything to fill in for a new title. The fields follow the status
/// (SPEC.md §5).
class NewTitleFields extends StatelessWidget {
  const NewTitleFields(
    this.form, {
    required this.entries,
    required this.isNarrow,
    required this.onSubmitted,
    required this.onPasteLink,
    required this.onOpen,
    super.key,
  });

  final NewTitleForm form;

  /// All that there are, whatever the list shows.
  final List<TaggedItem> entries;
  final bool isNarrow;

  /// Called with the Enter key.
  final VoidCallback onSubmitted;

  /// Called to fill in the link from the clipboard.
  final VoidCallback onPasteLink;

  /// Called with the id of an entry to show instead.
  final ValueChanged<String> onOpen;

  static const _gap = 12.0;

  double get _fieldHeight => isNarrow ? 40 : 34;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final texts = AppLocalizations.of(context);
      // Large text needs more room, as in the list.
      final width = constraints.maxWidth / textScaleOf(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          _titleAndYear(context, texts),
          _typeAndStatus(context, texts, width),
          if (form.status != MediaStatus.watchlist)
            _extraFields(context, texts, width),
          _withProblem(texts, const [ItemField.link], _link(texts, width)),
          _withProblem(
            texts,
            const [ItemField.tags],
            LabeledField(
              texts.columnTags,
              child: TagField(
                key: _keyOf(ItemField.tags),
                tags: form.tags,
                known: [for (final tag in usedTags(entries)) tag.name],
                controller: form.controllerOf(ItemField.tags),
                focus: form.focusOf(ItemField.tags),
                onAdded: form.addTag,
                onRemoved: form.removeTag,
                onChanged: () => form.textChanged(ItemField.tags),
                onSubmitted: onSubmitted,
                hasProblem: _isWrong(ItemField.tags),
                isNarrow: isNarrow,
              ),
            ),
          ),
          _withProblem(texts, const [
            ItemField.note,
          ], _labeled(texts.fieldNote, ItemField.note, hint: texts.noteHint)),
          _withProblem(
            texts,
            const [ItemField.details],
            _labeled(
              texts.fieldDetails,
              ItemField.details,
              hint: texts.detailsHint,
              maxLines: 6,
            ),
          ),
        ],
      );
    },
  );

  Widget _titleAndYear(BuildContext context, AppLocalizations texts) {
    final tokens = DesignTokens.of(context);
    final found = form.yearInTitle;
    final same = findSameTitle(
      entries,
      form.textOf(ItemField.title),
      form.year,
      today: form.today(),
    );
    final release = form.status == MediaStatus.watchlist
        ? form.releaseDate
        : null;
    return _withProblem(
      texts,
      const [ItemField.title, ItemField.year],
      Row(
        spacing: 8,
        children: [
          Expanded(
            child: _field(
              texts.title,
              ItemField.title,
              hint: texts.title,
              isLarge: true,
            ),
          ),
          SizedBox(
            width: 76 * textScaleOf(context),
            child: _field(
              texts.columnYear,
              ItemField.year,
              // The year that the release date brings along.
              hint: release?.year.toString() ?? texts.columnYear,
              isLarge: true,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
      below: [
        if (found != null && found.isCertain)
          Text(texts.yearFromTitle('${found.year}'), style: tokens.small),
        if (found != null && !found.isCertain)
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(texts.yearInTitle('${found.year}'), style: tokens.small),
              TextAction(
                label: texts.yearNotInTitle,
                style: tokens.small.copyWith(fontWeight: FontWeight.w600),
                height: isNarrow ? 38 : 28,
                onPressed: () {
                  form.takeYearFromTitle();
                  form.goTo(ItemField.title);
                },
              ),
            ],
          ),
        if (same != null)
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  texts.alreadyThere(_describe(texts, same.item)),
                  style: tokens.small,
                ),
              ),
              KeepsFocus(
                TextAction(
                  label: texts.openEntry,
                  style: tokens.small.copyWith(fontWeight: FontWeight.w600),
                  height: isNarrow ? 38 : 28,
                  onPressed: () => onOpen(same.item.id),
                ),
              ),
            ],
          ),
      ],
    );
  }

  String _describe(AppLocalizations texts, MediaItem item) {
    final type = typeText(texts, item.type);
    return [
      item.year == null ? type : texts.typeFromYear(type, '${item.year}'),
      statusText(texts, item.status),
    ].join(', ');
  }

  Widget _typeAndStatus(
    BuildContext context,
    AppLocalizations texts,
    double width,
  ) {
    final type = LabeledField(
      texts.fieldType,
      child: SegmentSwitch(
        segments: [
          for (final type in MediaType.values)
            (
              value: type,
              label: typeText(texts, type),
              glyph: switch (type) {
                MediaType.movie => Glyph.movie,
                MediaType.series => Glyph.series,
              },
            ),
        ],
        selected: form.type,
        onSelected: (type) => form.type = type,
        segmentHeight: isNarrow ? 36 : 26,
      ),
    );
    final status = LabeledField(
      texts.columnStatus,
      child: SizedBox(
        width: double.infinity,
        child: ChoiceButton(
          name: texts.columnStatus,
          label: statusText(texts, form.status),
          selected: form.status,
          choices: () => [
            for (final MediaTab(:status) in MediaTab.values)
              if (status != null && status.isAllowedFor(form.type))
                (value: status, label: statusText(texts, status), detail: null),
          ],
          onSelected: (status) => form.status = status,
          // As high as the switch next to it.
          height: isNarrow ? 44 : 34,
        ),
      ),
    );
    final release = form.status == MediaStatus.watchlist
        ? _date(texts.fieldReleased, ItemField.releaseDate, texts.ifKnown)
        : null;
    final tokens = DesignTokens.of(context);
    return _withProblem(
      texts,
      [if (release != null) ItemField.releaseDate],
      width < 300
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: _gap,
              children: [type, status, ?release],
            )
          : width < 420 && release != null
          ? Column(
              spacing: _gap,
              children: [
                Row(
                  spacing: _gap,
                  children: [
                    type,
                    Expanded(child: status),
                  ],
                ),
                release,
              ],
            )
          : Row(
              spacing: _gap,
              children: [
                type,
                Expanded(child: status),
                if (release != null) Expanded(child: release),
              ],
            ),
      below: [
        if (release != null &&
            form.textOf(ItemField.releaseDate).trim().isNotEmpty)
          Text(_releaseInWords(texts), style: tokens.small),
      ],
    );
  }

  Widget _link(AppLocalizations texts, double width) => LabeledField(
    texts.fieldLink,
    child: Row(
      spacing: 8,
      children: [
        Expanded(
          child: _field(
            texts.fieldLink,
            ItemField.link,
            hint: texts.linkFormat,
          ),
        ),
        // Pressing it does not leave the field, which would point out what is
        // wrong with a text that is about to go away.
        TextFieldTapRegion(
          child: width < 300
              ? GlyphButton(
                  Glyph.paste,
                  label: texts.pasteLink,
                  size: _fieldHeight,
                  onPressed: onPasteLink,
                )
              : SecondaryButton(
                  label: texts.paste,
                  glyph: Glyph.paste,
                  tooltip: texts.pasteLink,
                  height: _fieldHeight,
                  onPressed: onPasteLink,
                ),
        ),
      ],
    ),
  );

  /// What belongs to the status is in a box of its own.
  Widget _extraFields(
    BuildContext context,
    AppLocalizations texts,
    double width,
  ) {
    final tokens = DesignTokens.of(context);
    final fields = form.extraFields;
    final columns = width >= 320
        ? 3
        : width >= 210
        ? 2
        : 1;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border.all(color: tokens.line),
        borderRadius: BorderRadius.circular(tokens.cardRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: _withProblem(
          texts,
          fields,
          LayoutBuilder(
            builder: (context, constraints) => Wrap(
              spacing: _gap,
              runSpacing: _gap,
              children: [
                for (final field in fields)
                  SizedBox(
                    width:
                        (constraints.maxWidth - (columns - 1) * _gap) / columns,
                    child: _extraField(texts, field),
                  ),
              ],
            ),
          ),
          below: [
            if (fields.contains(ItemField.releaseDate))
              Text(
                _releaseInWords(texts),
                style: tokens.small.copyWith(
                  color: form.releaseDate == null ? tokens.dim : null,
                ),
              ),
            if (fields.contains(ItemField.completedOn))
              Text(
                _dayInWords(texts),
                style: tokens.small.copyWith(
                  color: form.completedOn == null ? tokens.dim : null,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _extraField(AppLocalizations texts, ItemField field) =>
      switch (field) {
        ItemField.season => _number(texts, texts.fieldSeason, field),
        ItemField.episode => _number(texts, texts.fieldEpisode, field),
        ItemField.position => _labeled(
          texts.fieldPosition,
          field,
          hint: texts.positionFormat,
        ),
        ItemField.rating => _labeled(
          texts.columnRating,
          field,
          hint: texts.ratingFormat,
        ),
        ItemField.releaseDate => _date(
          texts.fieldContinues,
          field,
          texts.ifKnown,
        ),
        _ => _date(texts.columnWatchedOn, field, null),
      };

  /// What the app has understood, or examples of what it understands.
  String _releaseInWords(AppLocalizations texts) {
    final date = form.releaseDate;
    if (date == null) {
      return withReleaseExamples(texts.releaseDateExamples, form.today());
    }
    final words = formatReleaseDateInWords(texts, date);
    return date.isReleasedOn(form.today())
        ? texts.alreadyReleased(words)
        : words;
  }

  String _dayInWords(AppLocalizations texts) {
    if (form.textOf(ItemField.completedOn).trim().isEmpty) {
      return texts.dayUnknown;
    }
    final day = form.completedOn;
    if (day == null) return dayExamples(texts, form.today());
    final words = formatReleaseDateInWords(texts, ReleaseDate.onDay(day));
    return day.isAfter(form.today()) ? texts.dayAhead(words) : words;
  }

  bool _isWrong(ItemField field) => form.problemsIn([field]).isNotEmpty;

  /// Keeps what is typed going while a field moves to another place, because
  /// the window has become narrower or the status is another one.
  Key _keyOf(ItemField field) => GlobalObjectKey(form.focusOf(field));

  /// Says below [child] what is wrong with one of the [fields]. Otherwise shows
  /// what is [below].
  Widget _withProblem(
    AppLocalizations texts,
    List<ItemField> fields,
    Widget child, {
    List<Widget> below = const [],
  }) {
    final problems = form.problemsIn(fields);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        child,
        for (final problem in problems)
          ProblemText(
            problemText(
              texts,
              problem,
              entered: form.textOf(problem.field),
              status: form.status,
              today: form.today(),
            ),
            focus: form.focusOf(problem.field),
          ),
        if (problems.isEmpty) ...below,
      ],
    );
  }

  Widget _labeled(
    String label,
    ItemField field, {
    String? hint,
    int maxLines = 1,
  }) => LabeledField(
    label,
    child: _field(label, field, hint: hint, maxLines: maxLines),
  );

  Widget _field(
    String label,
    ItemField field, {
    String? hint,
    int maxLines = 1,
    bool isLarge = false,
    bool isPlain = false,
    TextAlign textAlign = TextAlign.start,
  }) => EntryField(
    key: _keyOf(field),
    label: label,
    hint: hint,
    controller: form.controllerOf(field),
    focus: form.focusOf(field),
    onChanged: () => form.textChanged(field),
    onSubmitted: onSubmitted,
    hasProblem: _isWrong(field),
    isLarge: isLarge,
    isPlain: isPlain,
    height: isLarge ? 40 : _fieldHeight,
    maxLines: maxLines,
    textAlign: textAlign,
  );

  /// The arrow keys go one step further.
  Widget _withSteps(ItemField field, Widget child) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
          form.step(field, 1),
      const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
          form.step(field, -1),
    },
    child: child,
  );

  Widget _date(String label, ItemField field, String? hint) =>
      _withSteps(field, _labeled(label, field, hint: hint));

  Widget _number(AppLocalizations texts, String label, ItemField field) {
    // The arrow keys do the same, so the Tab key does not stop here.
    Widget step(Glyph glyph, String name, int by) => ExcludeFocus(
      child: GlyphButton(
        glyph,
        label: name,
        size: isNarrow ? 36 : 30,
        onPressed: () => form.step(field, by),
      ),
    );
    return _withSteps(
      field,
      LabeledField(
        label,
        child: FieldFrame(
          focus: form.focusOf(field),
          hasProblem: _isWrong(field),
          child: Row(
            children: [
              step(Glyph.minus, texts.oneLess(label), -1),
              Expanded(
                child: _field(
                  label,
                  field,
                  isPlain: true,
                  textAlign: TextAlign.center,
                ),
              ),
              step(Glyph.plus, texts.oneMore(label), 1),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pressing the pointer here does not leave the field for text, which would
/// point out what is wrong with it just before the window closes.
class KeepsFocus extends StatelessWidget {
  const KeepsFocus(this.child, {super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => TextFieldTapRegion(child: child);
}
