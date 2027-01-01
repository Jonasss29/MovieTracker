import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/item_column.dart';
import 'package:movietracker/main_window/item_row.dart';
import 'package:movietracker/main_window/table_size.dart';
import 'package:movietracker/widgets/pressable.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// The entries of a tab as a table, or as single lines in a narrow window
/// (SPEC.md §3.2).
class ItemList extends StatefulWidget {
  const ItemList({
    required this.entries,
    required this.selectedId,
    required this.size,
    required this.columns,
    required this.sort,
    required this.today,
    required this.scroll,
    required this.focus,
    required this.onSort,
    required this.onSelected,
    super.key,
  });

  /// Below the last row.
  static const bottomMargin = 12.0;

  final List<TaggedItem> entries;
  final String? selectedId;
  final TableSize size;
  final List<ItemColumn> columns;
  final ItemSort sort;
  final Day today;
  final ScrollController scroll;

  /// The list as a whole is one stop of the Tab key.
  final FocusNode focus;

  /// Called with the order the user has clicked on.
  final ValueChanged<ItemSort> onSort;

  /// Called with the id of the entry.
  final ValueChanged<String> onSelected;

  /// From the top of one row to the next. All are equally high, so that the
  /// list can go to any of them without measuring the ones before.
  static double rowExtent(BuildContext context, TableSize size) {
    final tokens = DesignTokens.of(context);
    if (size != TableSize.narrow) {
      return boxHeight(context, tokens.rowHeight) + _rowGap;
    }
    double growth(TextStyle style) =>
        style.fontSize! * style.height! * (textScaleOf(context) - 1);
    final moreLines = narrowTitleLines(context) - 1;
    return tokens.narrowRowHeight +
        growth(tokens.body) +
        growth(tokens.small) +
        moreLines * boxHeight(context, 20) +
        _rowGap;
  }

  static const _rowGap = 1.0;

  @override
  State<ItemList> createState() => _ItemListState();
}

class _ItemListState extends State<ItemList> {
  static const _sideMargin = 12.0;
  static const _minTitleWidth = 130.0;
  static const _titleShare = 1.6;

  bool _hasFocus = false;

  List<double> _widths(BuildContext context, double available) {
    final scale = textScaleOf(context);
    final columns = widget.columns;
    final minWidth =
        _minTitleWidth + columns.fold(0.0, (sum, it) => sum + it.minWidth);
    final shares = _titleShare + columns.fold(0.0, (sum, it) => sum + it.share);
    final rest = math.max(
      0.0,
      available -
          2 * (_sideMargin + rowPadding) -
          symbolSize * symbolScaleOf(context) -
          (columns.length + 1) * columnGap -
          minWidth * scale,
    );
    return [
      for (final column in columns)
        column.minWidth * scale + rest * column.share / shares,
    ];
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final widths = _widths(context, constraints.maxWidth);
      return Column(
        children: [
          if (widget.size != TableSize.narrow)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: _sideMargin + rowPadding,
              ),
              child: _ColumnNames(
                columns: widget.columns,
                widths: widths,
                sort: widget.sort,
                onSort: widget.onSort,
              ),
            ),
          Expanded(
            child: Focus(
              focusNode: widget.focus,
              onFocusChange: (value) => setState(() => _hasFocus = value),
              child: _rows(context, widths),
            ),
          ),
        ],
      );
    },
  );

  // Without keys, so that other entries reuse the rows. That is what makes
  // changing the tab fast.
  Widget _rows(BuildContext context, List<double> widths) => ListView.builder(
    controller: widget.scroll,
    padding: const EdgeInsets.fromLTRB(
      _sideMargin,
      0,
      _sideMargin,
      ItemList.bottomMargin,
    ),
    itemExtent: ItemList.rowExtent(context, widget.size),
    itemCount: widget.entries.length,
    itemBuilder: (context, index) {
      final entry = widget.entries[index];
      final id = entry.item.id;
      final isSelected = id == widget.selectedId;
      return Padding(
        padding: const EdgeInsets.only(bottom: ItemList._rowGap),
        child: ItemRow(
          entry,
          size: widget.size,
          columns: widget.columns,
          widths: widths,
          today: widget.today,
          isSelected: isSelected,
          hasFocus: isSelected && _hasFocus,
          onPressed: () => widget.onSelected(id),
        ),
      );
    },
  );
}

/// The line above the table. A click sorts by a column.
class _ColumnNames extends StatelessWidget {
  const _ColumnNames({
    required this.columns,
    required this.widths,
    required this.sort,
    required this.onSort,
  });

  final List<ItemColumn> columns;
  final List<double> widths;
  final ItemSort sort;
  final ValueChanged<ItemSort> onSort;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    return SizedBox(
      height: boxHeight(context, DesignTokens.of(context).tableHeaderHeight),
      child: Row(
        spacing: columnGap,
        children: [
          SizedBox(width: symbolSize * symbolScaleOf(context)),
          Expanded(child: _name(context, texts.columnTitle, ItemSort.title)),
          for (final (index, column) in columns.indexed)
            SizedBox(
              width: widths[index],
              child: _name(
                context,
                column.label(texts),
                column.sort,
                alignment: column == ItemColumn.rating
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
              ),
            ),
        ],
      ),
    );
  }

  Widget _name(
    BuildContext context,
    String label,
    ItemSort? columnSort, {
    Alignment alignment = Alignment.centerLeft,
  }) {
    final tokens = DesignTokens.of(context);
    final isActive = columnSort == sort;
    Widget content(Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.small.copyWith(color: color),
          ),
        ),
        if (isActive) GlyphView(Glyph.down, color: color, size: 14),
      ],
    );
    return Align(
      alignment: alignment,
      child: columnSort == null
          ? content(tokens.dim)
          : Pressable(
              label: label,
              tooltip: AppLocalizations.of(context).sortByColumn,
              isSelected: isActive,
              radius: tokens.fieldRadius,
              ringDistance: 2,
              shrinks: false,
              onPressed: () => onSort(columnSort),
              builder: (context, {required isHovered}) => SizedBox(
                height: boxHeight(context, 28),
                child: content(
                  isActive || isHovered ? tokens.text : tokens.dim,
                ),
              ),
            ),
    );
  }
}
