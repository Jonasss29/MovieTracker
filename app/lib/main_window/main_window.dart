import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/sky.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/empty_view.dart';
import 'package:movietracker/main_window/header.dart';
import 'package:movietracker/main_window/item_list.dart';
import 'package:movietracker/main_window/list_filters.dart';
import 'package:movietracker/main_window/main_window_state.dart';
import 'package:movietracker/main_window/media_tab.dart';
import 'package:movietracker/main_window/provisional_new_title.dart';
import 'package:movietracker/main_window/tab_row.dart';
import 'package:movietracker/main_window/table_size.dart';
import 'package:movietracker/storage_problem_text.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Everything the user sees while the data are open (SPEC.md §3).
class MainWindow extends StatefulWidget {
  const MainWindow({required this.library, required this.sky, super.key});

  final MediaLibrary library;
  final ui.Image? sky;

  @override
  State<MainWindow> createState() => _MainWindowState();
}

class _MainWindowState extends State<MainWindow> {
  late final _state = MainWindowState(widget.library);
  final _scroll = _ListScrollController();
  final _focus = FocusNode(skipTraversal: true);
  final _listFocus = FocusNode();

  /// Height of a row in the current window.
  double _rowExtent = 1;

  @override
  void dispose() {
    _state.dispose();
    _scroll.dispose();
    _focus.dispose();
    _listFocus.dispose();
    super.dispose();
  }

  void _showTab(MediaTab tab) {
    if (tab == _state.tab) return _scrollTo(0);
    _state.showTab(
      tab,
      currentRow: _scroll.hasClients ? _scroll.offset / _rowExtent : 0,
    );
    _scrollTo(_state.topRow);
  }

  void _stepTab(int by) {
    final tabs = _state.tabs;
    final index = tabs.indexOf(_state.tab) + by;
    if (index >= 0 && index < tabs.length) _showTab(tabs[index]);
  }

  void _showType(MediaType? type) {
    if (type == _state.filter.type) return;
    _showOnly(_state.filter.copyWith(type: () => type));
  }

  void _showOnly(ItemFilter filter) {
    _state.showOnly(filter);
    _scrollTo(0);
  }

  void _sortBy(ItemSort sort) {
    _state.sortBy(sort);
    _scrollTo(0);
  }

  /// Before the next frame, so that the list never shows another place first.
  void _scrollTo(double row) {
    _scroll.start = row * _rowExtent;
    if (_scroll.hasClients) _scroll.jumpTo(_scroll.start);
  }

  void _select(String id) {
    _takeFocus();
    _state.select(id);
  }

  void _moveSelection(int by) {
    _takeFocus();
    _state.moveSelection(by);
    _reveal();
  }

  /// Takes the focus away from a button. Otherwise the next key would press
  /// that one and not mean the selected entry.
  void _takeFocus() {
    if (!_listFocus.hasFocus) _focus.requestFocus();
  }

  int get _rowsPerPage => !_scroll.hasClients
      ? 1
      : math.max(1, _scroll.position.viewportDimension ~/ _rowExtent - 1);

  /// Scrolls just as far as needed to see the whole selected row.
  void _reveal() {
    final index = _state.selectedIndex;
    if (index < 0 || !_scroll.hasClients) return;
    final ScrollPosition(:pixels, :viewportDimension) = _scroll.position;
    final top = index * _rowExtent;
    final isLast = index == _state.visible.length - 1;
    final end = top + _rowExtent + (isLast ? ItemList.bottomMargin : 0);
    if (pixels > top || end - top > viewportDimension) {
      _scroll.jumpTo(top);
    } else if (pixels < end - viewportDimension) {
      _scroll.jumpTo(end - viewportDimension);
    }
  }

  void _openNewTitle() =>
      unawaited(showProvisionalNewTitle(context, widget.library));

  @override
  Widget build(BuildContext context) {
    SingleActivator control(LogicalKeyboardKey key) =>
        SingleActivator(key, control: true, includeRepeats: false);
    return Sky(
      image: widget.sky,
      child: Material(
        type: MaterialType.transparency,
        child: CallbackShortcuts(
          bindings: {
            control(LogicalKeyboardKey.keyN): _openNewTitle,
            control(LogicalKeyboardKey.digit1): () => _showType(null),
            control(LogicalKeyboardKey.digit2): () =>
                _showType(MediaType.movie),
            control(LogicalKeyboardKey.digit3): () =>
                _showType(MediaType.series),
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                _stepTab(-1),
            const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                _stepTab(1),
            for (final (key, step) in [
              (LogicalKeyboardKey.arrowUp, () => -1),
              (LogicalKeyboardKey.arrowDown, () => 1),
              (LogicalKeyboardKey.pageUp, () => -_rowsPerPage),
              (LogicalKeyboardKey.pageDown, () => _rowsPerPage),
              (LogicalKeyboardKey.home, () => -_state.visible.length),
              (LogicalKeyboardKey.end, () => _state.visible.length),
            ])
              SingleActivator(key): () => _moveSelection(step()),
          },
          // Takes the keys as long as nothing else has the focus.
          child: Focus(
            focusNode: _focus,
            autofocus: true,
            child: LayoutBuilder(
              builder: (context, constraints) => ListenableBuilder(
                listenable: _state,
                builder: (context, _) => _content(
                  context,
                  TableSize.of(context, constraints.maxWidth),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, TableSize size) {
    final rowExtent = ItemList.rowExtent(context, size);
    _scroll.stretch(rowExtent / _rowExtent);
    _rowExtent = rowExtent;
    final filters = ListFilters(
      size: size,
      filter: _state.filter,
      tags: () => _state.tags,
      onFilter: _showOnly,
    );
    final isNarrow = size == TableSize.narrow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The Tab key finishes one area before it goes to the next one.
        FocusTraversalGroup(
          child: Header(
            size: size,
            type: _state.filter.type,
            onType: _showType,
            onNew: _openNewTitle,
            filters: isNarrow ? null : filters,
          ),
        ),
        FocusTraversalGroup(
          child: TabRow(
            size: size,
            tabs: _state.tabs,
            selected: _state.tab,
            countOf: _state.countOf,
            onSelected: _showTab,
            onStep: _stepTab,
          ),
        ),
        const SizedBox(height: 8),
        if (isNarrow)
          FocusTraversalGroup(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Row(
                spacing: 8,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: filters),
                  Flexible(
                    child: SortChoice(
                      tab: _state.tab,
                      sort: _state.sort,
                      onSort: _sortBy,
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: FocusTraversalGroup(
            child: GestureDetector(
              onHorizontalDragEnd: isNarrow
                  ? (details) => _swipe(details.primaryVelocity ?? 0)
                  : null,
              child: _list(context, size),
            ),
          ),
        ),
      ],
    );
  }

  /// Ignores movements that are too slow to be meant as a swipe.
  void _swipe(double velocity) {
    if (velocity.abs() > 200) _stepTab(velocity < 0 ? 1 : -1);
  }

  Widget _list(BuildContext context, TableSize size) {
    final texts = AppLocalizations.of(context);
    if (_state.error case final error?) {
      return EmptyView(
        title: texts.listNotRead,
        text: error is StorageException
            ? storageProblemText(texts, error.problem)
            : texts.unexpectedError,
      );
    }
    if (!_state.isReady) return const SizedBox();
    if (_state.isEmpty) {
      return EmptyView(
        title: texts.noItems,
        text: texts.noItemsHelp,
        action: PrimaryButton(
          label: texts.addFirstTitle,
          glyph: Glyph.plus,
          onPressed: _openNewTitle,
        ),
      );
    }
    if (_state.isFilteredOut) {
      return EmptyView(
        title: texts.noMatches,
        text: texts.activeFilters(activeFilters(texts, _state.filter)),
        action: PrimaryButton(
          label: texts.clearFilters,
          onPressed: () => _showOnly(const ItemFilter()),
        ),
      );
    }
    if (_state.visible.isEmpty) {
      return EmptyView(
        title: texts.tabEmpty,
        text: _state.tab.explanation(texts),
      );
    }
    return ItemList(
      entries: _state.visible,
      selectedId: _state.selectedId,
      size: size,
      columns: _state.tab.columns(size),
      sort: _state.sort,
      today: _state.today,
      scroll: _scroll,
      focus: _listFocus,
      // A second click on a column goes back to the order of the tab.
      onSort: (sort) => _sortBy(sort == _state.sort ? _state.tab.sort : sort),
      onSelected: _select,
    );
  }
}

/// Lets a list that was gone, because another tab is empty, begin at [start].
class _ListScrollController extends ScrollController {
  _ListScrollController() : super(keepScrollOffset: false);

  double start = 0;

  @override
  double get initialScrollOffset => start;

  /// Keeps the same rows in view when all of them change their height. To be
  /// called before the list is laid out again.
  void stretch(double factor) {
    if (factor == 1) return;
    start *= factor;
    if (hasClients) position.correctPixels(position.pixels * factor);
  }
}
