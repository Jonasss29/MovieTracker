import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movietracker/design/design_tokens.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/sky.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/empty_view.dart';
import 'package:movietracker/main_window/header.dart';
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
  final _scroll = ScrollController();

  @override
  void dispose() {
    _state.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _showTab(MediaTab tab) {
    if (tab == _state.tab) return _scrollTo(0);
    _state.showTab(tab, currentOffset: _scroll.hasClients ? _scroll.offset : 0);
    _scrollTo(_state.offset);
  }

  void _stepTab(int by) {
    final tabs = _state.tabs;
    final index = tabs.indexOf(_state.tab) + by;
    if (index >= 0 && index < tabs.length) _showTab(tabs[index]);
  }

  void _showType(MediaType? type) {
    if (type == _state.type) return;
    _state.showType(type);
    _scrollTo(0);
  }

  /// Before the next frame, so that the list never shows another place first.
  void _scrollTo(double offset) {
    if (_scroll.hasClients) _scroll.jumpTo(offset);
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
          },
          // Takes the keys as long as nothing else has the focus.
          child: Focus(
            autofocus: true,
            skipTraversal: true,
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

  Widget _content(BuildContext context, TableSize size) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // The Tab key finishes one area before it goes to the next one.
      FocusTraversalGroup(
        child: Header(
          size: size,
          type: _state.type,
          onType: _showType,
          onNew: _openNewTitle,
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
      Expanded(
        child: FocusTraversalGroup(
          child: GestureDetector(
            onHorizontalDragEnd: size == TableSize.narrow
                ? (details) => _swipe(details.primaryVelocity ?? 0)
                : null,
            child: _list(context),
          ),
        ),
      ),
    ],
  );

  /// Ignores movements that are too slow to be meant as a swipe.
  void _swipe(double velocity) {
    if (velocity.abs() > 200) _stepTab(velocity < 0 ? 1 : -1);
  }

  Widget _list(BuildContext context) {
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
    final items = _state.visible;
    if (items.isEmpty) {
      return EmptyView(
        title: texts.tabEmpty,
        text: _state.tab.explanation(texts),
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      itemCount: items.length,
      itemBuilder: (context, index) => _ProvisionalRow(items[index]),
    );
  }
}

/// The next step replaces it with the table (PLAN.md §6, phase 4).
class _ProvisionalRow extends StatelessWidget {
  const _ProvisionalRow(this.item);

  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final tokens = DesignTokens.of(context);
    return Container(
      constraints: BoxConstraints(
        minHeight: boxHeight(context, tokens.rowHeight),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        spacing: 14,
        children: [
          GlyphView(
            item.type == MediaType.movie ? Glyph.movie : Glyph.series,
            color: tokens.dim,
          ),
          Expanded(
            child: Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
