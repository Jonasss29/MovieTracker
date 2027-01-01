import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/item_column.dart';
import 'package:movietracker/main_window/table_size.dart';
import 'package:movietracker/widgets/focus_ring.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Between the symbol, the title and the columns.
const columnGap = 14.0;

/// Between the edge of a row and its content.
const rowPadding = 10.0;

const symbolSize = 18.0;

/// One entry in the list (SPEC.md §3.4).
class ItemRow extends StatefulWidget {
  const ItemRow(
    this.entry, {
    required this.size,
    required this.columns,
    required this.widths,
    required this.today,
    required this.isSelected,
    required this.hasFocus,
    required this.onPressed,
    super.key,
  });

  final TaggedItem entry;
  final TableSize size;
  final List<ItemColumn> columns;

  /// One for each of the [columns]. Not used in a narrow window.
  final List<double> widths;
  final Day today;
  final bool isSelected;

  /// Whether to show that the keyboard focus is in the list.
  final bool hasFocus;
  final VoidCallback onPressed;

  @override
  State<ItemRow> createState() => _ItemRowState();
}

class _ItemRowState extends State<ItemRow> {
  bool _isHovered = false;

  MediaItem get _item => widget.entry.item;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    final dim = widget.isSelected || _isHovered
        ? tokens.selectedDim
        : tokens.dim;
    final isNarrow = widget.size == TableSize.narrow;
    return Semantics(
      container: true,
      excludeSemantics: true,
      selected: widget.isSelected,
      label: _description(context),
      onTap: widget.onPressed,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          child: CustomPaint(
            foregroundPainter: widget.hasFocus
                ? FocusRing(tokens.accent, tokens.rowRadius, -1)
                : null,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: rowPadding),
              decoration: BoxDecoration(
                color: widget.isSelected
                    ? tokens.selected
                    : _isHovered
                    ? tokens.rowHover
                    : null,
                borderRadius: BorderRadius.circular(tokens.rowRadius),
              ),
              child: Row(
                spacing: columnGap,
                children: [
                  GlyphView(
                    _item.type == MediaType.movie ? Glyph.movie : Glyph.series,
                    color: dim,
                    size: symbolSize,
                  ),
                  Expanded(
                    child: isNarrow
                        ? _titleAbove(context, dim)
                        : _titleBeside(context, dim),
                  ),
                  if (!isNarrow) ..._values(context, dim),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _title(
    BuildContext context,
    Color dim, {
    int maxLines = 1,
    bool withYear = false,
  }) {
    final tokens = DesignTokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 7,
      children: [
        Flexible(
          child: Text(
            _item.title,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (_item.year case final year? when withYear)
          Text(year.toString(), style: tokens.value.copyWith(color: dim)),
        if (_item.favorite)
          GlyphView(Glyph.star, color: tokens.favorite, isFilled: true),
      ],
    );
  }

  /// The title in a window that is not narrow, with the note behind it.
  Widget _titleBeside(BuildContext context, Color dim) {
    final note = _item.note;
    return CustomMultiChildLayout(
      delegate: _TitleFirst(minNoteWidth: 80 * textScaleOf(context)),
      children: [
        LayoutId(
          id: _Part.title,
          child: _title(
            context,
            dim,
            withYear: !widget.columns.contains(ItemColumn.year),
          ),
        ),
        if (note != null)
          LayoutId(
            id: _Part.note,
            // Without enough room, it has no width at all.
            child: ClipRect(
              child: Text(
                note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesignTokens.of(context).small.copyWith(color: dim),
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _values(BuildContext context, Color dim) => [
    for (final (index, column) in widget.columns.indexed)
      SizedBox(
        width: widget.widths[index],
        child: Text(
          column.valueOf(context, widget.entry, widget.today) ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: column == ItemColumn.rating ? TextAlign.end : null,
          style: DesignTokens.of(context).value
              .copyWith(color: column.isDim ? dim : null),
        ),
      ),
  ];

  /// The title in a narrow window, with everything else below it.
  Widget _titleAbove(BuildContext context, Color dim) {
    final texts = AppLocalizations.of(context);
    final tokens = DesignTokens.of(context);
    final parts = [
      for (final column in widget.columns)
        if (column.valueOf(context, widget.entry, widget.today)
            case final value?)
          (
            column == ItemColumn.rating ? texts.ratingValue(value) : value,
            column.isDim ? dim : tokens.text,
          ),
      if (_item.year case final year?) ('$year', dim),
      if (_item.note case final note?) (note, dim),
    ];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(context, dim, maxLines: narrowTitleLines(context)),
        if (parts.isNotEmpty)
          Text.rich(
            TextSpan(
              children: [
                for (final (index, (text, color)) in parts.indexed) ...[
                  if (index > 0) const TextSpan(text: valueSeparator),
                  TextSpan(
                    text: text,
                    style: TextStyle(color: color),
                  ),
                ],
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.small.copyWith(color: dim),
          ),
      ],
    );
  }

  String _description(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return [
      _item.title,
      typeText(texts, _item.type),
      if (_item.favorite) texts.favorite,
      if (_item.year != null && !widget.columns.contains(ItemColumn.year))
        '${_item.year}',
      for (final column in widget.columns)
        if (column.valueOf(context, widget.entry, widget.today)
            case final value?)
          [column.label(texts), value].join(' '),
      ?_item.note,
    ].join(', ');
  }
}

/// Large text leaves little room next to each other, so titles get a second
/// line in a narrow window.
int narrowTitleLines(BuildContext context) =>
    textScaleOf(context) >= 1.5 ? 2 : 1;

enum _Part { title, note }

/// Gives the title as much room as it needs, and the note what is left.
class _TitleFirst extends MultiChildLayoutDelegate {
  _TitleFirst({required this.minNoteWidth});

  static const _gap = 12.0;

  final double minNoteWidth;

  @override
  void performLayout(Size size) {
    Offset centered(double left, Size child) =>
        Offset(left, ((size.height - child.height) / 2).roundToDouble());

    final title = layoutChild(_Part.title, BoxConstraints.loose(size));
    positionChild(_Part.title, centered(0, title));
    if (!hasChild(_Part.note)) return;
    final left = math.min(title.width + _gap, size.width);
    final room = size.width - left;
    final note = layoutChild(
      _Part.note,
      BoxConstraints(
        maxWidth: room < minNoteWidth ? 0 : room,
        maxHeight: size.height,
      ),
    );
    positionChild(_Part.note, centered(left, note));
  }

  @override
  bool shouldRelayout(_TitleFirst old) => old.minNoteWidth != minNoteWidth;
}
