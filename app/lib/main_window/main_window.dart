import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movietracker/design/glyph.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/design/sky.dart';
import 'package:movietracker/desktop/browser.dart';
import 'package:movietracker/desktop/clipboard.dart';
import 'package:movietracker/formats.dart';
import 'package:movietracker/item_sheet/item_sheet.dart';
import 'package:movietracker/l10n/generated/app_localizations.dart';
import 'package:movietracker/main_window/empty_view.dart';
import 'package:movietracker/main_window/header.dart';
import 'package:movietracker/main_window/item_list.dart';
import 'package:movietracker/main_window/list_filters.dart';
import 'package:movietracker/main_window/main_window_state.dart';
import 'package:movietracker/main_window/media_tab.dart';
import 'package:movietracker/main_window/tab_row.dart';
import 'package:movietracker/main_window/table_size.dart';
import 'package:movietracker/main_window/window_size.dart';
import 'package:movietracker/new_title/new_title_draft.dart';
import 'package:movietracker/new_title/new_title_form.dart';
import 'package:movietracker/new_title/new_title_window.dart';
import 'package:movietracker/notice/notice.dart';
import 'package:movietracker/notice/notice_bar.dart';
import 'package:movietracker/storage_problem_text.dart';
import 'package:movietracker/widgets/buttons.dart';
import 'package:movietracker/widgets/entry_field.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Everything the user sees while the data are open (SPEC.md §3).
class MainWindow extends StatefulWidget {
  const MainWindow({
    required this.library,
    required this.sky,
    required this.split,
    required this.drafts,
    this.draft,
    super.key,
  });

  final MediaLibrary library;
  final ui.Image? sky;
  final WindowSplit split;
  final DraftKeeper drafts;

  /// What was in the window for a new title when the app was closed.
  final NewTitleDraft? draft;

  @override
  State<MainWindow> createState() => _MainWindowState();
}

class _MainWindowState extends State<MainWindow> {
  late final _state = MainWindowState(widget.library)
    ..addListener(_stateChanged);
  final _scroll = _ListScrollController();
  final _focus = FocusNode(skipTraversal: true);
  final _listFocus = FocusNode();
  final _sheetFocus = FocusNode();

  /// Height of a row in the current window.
  double _rowExtent = 1;

  /// Where the current window has room for an entry.
  SheetPlace _place = SheetPlace.above;

  final _notices = NoticeBoard();

  /// Null while the window for a new title is closed.
  NewTitleForm? _newTitle;
  bool _isUndoing = false;

  /// The entry whose link waits until the user knows about the browser.
  String? _questionFor;
  bool _isBrowserExplained = false;

  /// Whether an entry was open before the last change.
  bool _wasOpen = false;
  bool _hasStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasStarted) return;
    _hasStarted = true;
    widget.drafts.current = () => _newTitle?.draft;
    if (widget.draft case final draft?) _newTitle = _formWith(draft);
  }

  @override
  void dispose() {
    widget.drafts.current = null;
    _notices.dispose();
    _state.dispose();
    _scroll.dispose();
    _focus.dispose();
    _listFocus.dispose();
    _sheetFocus.dispose();
    super.dispose();
  }

  /// Whether the entry hides the list. Then nobody would see what changes
  /// there.
  bool get _isListHidden => _place == SheetPlace.full && _state.isOpen;

  void _showTab(MediaTab tab) {
    if (tab == _state.tab) return _scrollTo(0);
    _state.showTab(
      tab,
      currentRow: _scroll.hasClients ? _scroll.offset / _rowExtent : 0,
    );
    _scrollTo(_state.topRow);
  }

  void _stepTab(int by) {
    if (_isListHidden) return;
    final tabs = _state.tabs;
    final index = tabs.indexOf(_state.tab) + by;
    if (index >= 0 && index < tabs.length) _showTab(tabs[index]);
  }

  void _showType(MediaType? type) {
    if (_isListHidden || type == _state.filter.type) return;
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

  /// The user has clicked on a row.
  void _pressRow(String id) {
    _takeFocus();
    if (_place == SheetPlace.beside) return _state.select(id);
    _state.open(id);
    _keepFocus();
  }

  /// Opens the entry and goes on there with the keyboard.
  void _openSelected() {
    final id = _state.selectedId;
    if (id == null) return;
    if (_place != SheetPlace.beside) _state.open(id);
    _focusSheet();
  }

  void _focusSheet() => _afterFrame(_sheetFocus.requestFocus);

  /// Goes back to the list with the Esc key. False if the user is there
  /// already.
  bool _leaveSheet() {
    if (_questionFor != null) {
      _endQuestion();
      return true;
    }
    if (_place != SheetPlace.beside) {
      if (!_state.isOpen) return false;
      _state.close();
    } else {
      if (!_sheetFocus.hasFocus) return false;
      _focus.requestFocus();
    }
    return true;
  }

  Future<void> _splitWindow(WindowSize size, {required bool isOn}) async {
    final texts = AppLocalizations.of(context);
    final isSaved = widget.split.change(size, isOn: isOn);
    // Otherwise the entry would only move above the list.
    if (!isOn) _state.close();
    setState(() {});
    _endQuestion();
    _keepFocus();
    try {
      await isSaved;
    } on Object catch (error) {
      if (!mounted) return;
      _showProblem(
        texts.settingNotSaved(errorText(texts, error)),
        retry: () => _splitWindow(size, isOn: widget.split.isOnIn(size)),
      );
    }
  }

  /// An entry also closes with another tab, for example, and may have had the
  /// focus.
  void _stateChanged() {
    if (_wasOpen && !_state.isOpen) _keepFocus();
    _wasOpen = _state.isOpen;
    if (_questionFor != _state.selected?.item.id) _endQuestion();
  }

  /// Without a place for the focus, no key would work anymore.
  void _keepFocus() => _afterFrame(() {
    // It goes back by itself to what had it before, if that is still there.
    FocusManager.instance.applyFocusChangesIfNeeded();
    final area = _isListHidden ? _sheetFocus : _focus;
    if (!area.hasFocus) area.requestFocus();
  });

  /// As soon as everything is where it belongs. Not below the window for a new
  /// title, which has the focus then.
  void _afterFrame(VoidCallback action) => WidgetsBinding.instance
    ..addPostFrameCallback((_) {
      if (mounted && _newTitle == null) action();
    })
    ..ensureVisualUpdate();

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

  NewTitleForm _formWith(NewTitleDraft draft) => NewTitleForm(
    draft,
    AppLocalizations.of(context),
    today: () => widget.library.today,
  );

  void _openNewTitle([NewTitleDraft? draft]) {
    if (_newTitle != null) return;
    _notices.clear();
    setState(
      () => _newTitle = _formWith(
        draft ?? NewTitleDraft(type: _state.filter.type ?? MediaType.movie),
      ),
    );
  }

  void _closeNewTitle() {
    // Nobody brings it back from the database anymore.
    unawaited(widget.drafts.discard());
    _newTitle?.isClosing = true;
    setState(() => _newTitle = null);
    // Only then something else can have the focus again.
    _keepFocus();
  }

  void _cancelNewTitle() {
    final form = _newTitle;
    if (form == null || form.isSaving) return;
    final draft = form.draft;
    _closeNewTitle();
    if (!draft.isFilled) return _notices.clear();
    final texts = AppLocalizations.of(context);
    _notices.show(
      Notice(
        texts.titleDiscarded,
        action: (
          label: texts.bringBack,
          keys: null,
          onPressed: () => _openNewTitle(draft),
        ),
      ),
    );
  }

  /// Shows the entry [id] instead of the window for a new title.
  void _openInstead(String id) {
    if (_newTitle?.isSaving ?? true) return;
    _cancelNewTitle();
    _state.open(id);
    _reveal();
    _focusSheet();
  }

  /// With [thenNext], the window stays open for the next title.
  Future<void> _saveNewTitle({bool thenNext = false}) async {
    final form = _newTitle;
    if (form == null || form.isSaving) return;
    final item = form.read();
    // Makes room for what is wrong.
    if (item == null) return _notices.clear();
    final texts = AppLocalizations.of(context);
    form.isSaving = true;
    final String id;
    try {
      id = await widget.library.createItem(item);
    } on InvalidItemException catch (error) {
      // The day has changed since it was checked.
      if (mounted) form.complain(error.fields);
      return;
    } on Object catch (error) {
      if (!mounted) return;
      return _showProblem(
        texts.titleNotSaved(errorText(texts, error)),
        retry: () => _saveNewTitle(thenNext: thenNext),
      );
    } finally {
      form.isSaving = false;
    }
    if (!mounted) return;
    if (thenNext) {
      unawaited(widget.drafts.discard());
      form.startAgain();
    } else {
      _closeNewTitle();
    }
    _notices.show(
      Notice(
        texts.titleSaved(
          shorten(texts, item.title.trim()),
          statusText(texts, item.status),
        ),
        action: _undoAction(texts),
      ),
    );
    if (await _state.selectCreated(id) && mounted) _reveal();
  }

  Future<void> _copyLink(MediaItem item) async {
    _endQuestion();
    final texts = AppLocalizations.of(context);
    final link = item.link;
    if (link == null) return _notices.show(Notice(texts.noLink));
    final isCopied = await copyProtected(link);
    if (!mounted) return;
    if (!isCopied) {
      return _showProblem(texts.linkNotCopied, retry: () => _copyLink(item));
    }
    _notices.show(Notice(texts.linkCopied(shorten(texts, item.title))));
  }

  Future<void> _pasteLink(MediaItem item) async {
    _endQuestion();
    final link = await _readLink();
    if (link != null) await _saveLink(item, link);
  }

  Future<void> _saveLink(MediaItem item, String link) async {
    final texts = AppLocalizations.of(context);
    final title = shorten(texts, item.title);
    final bool hasChanged;
    try {
      hasChanged = await widget.library.updateItem(
        item.id,
        ItemEdit(link: () => link),
      );
    } on InvalidItemException {
      // Anything else has been checked before.
      if (mounted) _notices.show(Notice(texts.linkTooLong));
      return;
    } on Object catch (error) {
      if (!mounted) return;
      return _showProblem(
        texts.linkNotSaved(errorText(texts, error)),
        retry: () => _saveLink(item, link),
      );
    }
    if (!mounted) return;
    _notices.show(
      hasChanged
          ? Notice(
              texts.linkSaved(title, shorten(texts, linkHost(link))),
              action: _undoAction(texts),
            )
          : Notice(texts.linkAlreadySaved(title)),
    );
  }

  Future<void> _openLink(MediaItem item) async {
    try {
      _isBrowserExplained |=
          await widget.library.setting(Setting.browserExplained) != null;
    } on Object {
      // Explaining it once more does no harm.
    }
    if (!mounted) return;
    if (_isBrowserExplained) return _openInBrowser(item);
    if (_state.selected?.item.id != item.id) return;
    setState(() => _questionFor = item.id);
  }

  Future<void> _confirmOpening(MediaItem item) async {
    _endQuestion();
    _isBrowserExplained = true;
    unawaited(_openInBrowser(item));
    try {
      await widget.library.saveSetting(Setting.browserExplained, 'true');
    } on Object {
      // It is explained again after the next start.
    }
  }

  void _endQuestion() {
    if (_questionFor == null) return;
    setState(() => _questionFor = null);
    _keepFocus();
  }

  Future<void> _openInBrowser(MediaItem item) async {
    final texts = AppLocalizations.of(context);
    final link = item.link;
    if (link == null) return;
    _notices.clear();
    if (await openInBrowser(link) || !mounted) return;
    _notices.show(
      Notice(
        texts.linkNotOpened,
        isProblem: true,
        action: (
          label: texts.copyLinkInstead,
          keys: null,
          onPressed: () => unawaited(_copyLink(item)),
        ),
      ),
    );
  }

  /// For the link of a new title.
  Future<void> _pasteIntoNewTitle() async {
    final form = _newTitle;
    final link = await _readLink();
    if (link == null || form == null || form != _newTitle) return;
    _notices.clear();
    form
      ..setText(ItemField.link, link)
      ..goTo(ItemField.link);
  }

  /// The link in the clipboard. If there is none, the user gets to know and the
  /// result is null.
  Future<String?> _readLink() async {
    final texts = AppLocalizations.of(context);
    String? link;
    var problem = texts.noLinkInClipboard;
    try {
      link = (await readClipboard())?.trim();
    } on PlatformException {
      problem = texts.clipboardNotRead;
    }
    if (!mounted) return null;
    if (link != null && isLink(link)) return link;
    _notices.show(Notice(problem));
    return null;
  }

  Future<void> _undo() async {
    if (_isUndoing) return;
    _isUndoing = true;
    final texts = AppLocalizations.of(context);
    try {
      final hasUndone = await widget.library.undo();
      if (!mounted) return;
      _notices.show(Notice(hasUndone ? texts.undone : texts.nothingToUndo));
    } on Object catch (error) {
      if (!mounted) return;
      _showProblem(texts.notUndone(errorText(texts, error)), retry: _undo);
    } finally {
      _isUndoing = false;
    }
  }

  NoticeAction _undoAction(AppLocalizations texts) => (
    label: texts.undo,
    keys: texts.undoKeys,
    onPressed: () => unawaited(_undo()),
  );

  void _showProblem(String text, {required Future<void> Function() retry}) =>
      _notices.show(
        Notice(
          text,
          isProblem: true,
          action: (
            label: AppLocalizations.of(context).retry,
            keys: null,
            onPressed: () => unawaited(retry()),
          ),
        ),
      );

  /// The keys that work everywhere in the window.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    bool isPressed(LogicalKeyboardKey key, {bool control = false}) =>
        SingleActivator(
          key,
          control: control,
          includeRepeats: false,
        ).accepts(event, HardwareKeyboard.instance);

    if (isPressed(LogicalKeyboardKey.keyZ, control: true)) {
      // There it takes back what has been typed.
      if (_isTyping) return KeyEventResult.ignored;
      unawaited(_undo());
    } else if (_newTitle == null) {
      if (isPressed(LogicalKeyboardKey.escape)) {
        if (!_leaveSheet()) return KeyEventResult.ignored;
      } else if ((isPressed(LogicalKeyboardKey.enter) ||
              isPressed(LogicalKeyboardKey.numpadEnter)) &&
          // Everywhere else, it presses what has the focus.
          (_focus.hasPrimaryFocus || _listFocus.hasPrimaryFocus)) {
        _openSelected();
      } else {
        return KeyEventResult.ignored;
      }
    } else if (isPressed(LogicalKeyboardKey.escape)) {
      _cancelNewTitle();
    } else if (isPressed(LogicalKeyboardKey.enter, control: true) ||
        isPressed(LogicalKeyboardKey.numpadEnter, control: true)) {
      unawaited(_saveNewTitle(thenNext: true));
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// Whether a field for text has the focus.
  bool get _isTyping =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorStateOfType<EditableTextState>() !=
      null;

  @override
  Widget build(BuildContext context) => Sky(
    image: widget.sky,
    child: Material(
      type: MaterialType.transparency,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: NotificationListener<CopyFailed>(
          onNotification: (_) {
            final texts = AppLocalizations.of(context);
            _notices.show(Notice(texts.textNotCopied, isProblem: true));
            return true;
          },
          // Gets the focus when a field loses it, so that the keys still work.
          child: FocusScope(
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  _layers(context, constraints.maxWidth),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _layers(BuildContext context, double width) {
    final form = _newTitle;
    final size = WindowSize.of(context, width);
    final isNarrow = size == WindowSize.narrow;
    final canSplit = size.canSplit(context, width);
    final place = isNarrow
        ? SheetPlace.full
        : canSplit && widget.split.isOnIn(size)
        ? SheetPlace.beside
        : SheetPlace.above;
    if (place != _place) {
      _place = place;
      _questionFor = null;
      _keepFocus();
    }
    final notice = NoticeBar(
      _notices,
      isNarrow: isNarrow,
      showsKeys: form == null && !isNarrow,
      onUsed: () => form == null ? _takeFocus() : form.goTo(ItemField.title),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: form != null,
          child: _shortcuts(
            ListenableBuilder(
              listenable: _state,
              builder: (context, _) =>
                  _page(context, width, canSplit ? size : null),
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: motionOf(context),
          layoutBuilder: (current, previous) =>
              Stack(fit: StackFit.expand, children: [...previous, ?current]),
          child: form == null
              ? const SizedBox()
              : NewTitleWindow(
                  key: ObjectKey(form),
                  form,
                  entries: () => _state.entries,
                  isNarrow: isNarrow,
                  onSave: () => unawaited(_saveNewTitle()),
                  onSaveAndNext: () => unawaited(_saveNewTitle(thenNext: true)),
                  onCancel: _cancelNewTitle,
                  onPasteLink: () => unawaited(_pasteIntoNewTitle()),
                  onOpen: _openInstead,
                  notice: isNarrow ? notice : null,
                ),
        ),
        if (form == null || !isNarrow)
          Positioned(
            left: 12,
            right: 12,
            bottom: 18,
            child: Center(child: notice),
          ),
      ],
    );
  }

  VoidCallback _withSelected(Future<void> Function(MediaItem item) action) =>
      () {
        final entry = _state.selected;
        if (entry != null) unawaited(action(entry.item));
      };

  /// The keys for the list and the entry, which do not work while a window
  /// covers them.
  Widget _shortcuts(Widget child) {
    SingleActivator control(LogicalKeyboardKey key) =>
        SingleActivator(key, control: true, includeRepeats: false);
    return CallbackShortcuts(
      bindings: {
        control(LogicalKeyboardKey.keyN): _openNewTitle,
        control(LogicalKeyboardKey.keyC): _withSelected(_copyLink),
        control(LogicalKeyboardKey.keyV): _withSelected(_pasteLink),
        control(LogicalKeyboardKey.digit1): () => _showType(null),
        control(LogicalKeyboardKey.digit2): () => _showType(MediaType.movie),
        control(LogicalKeyboardKey.digit3): () => _showType(MediaType.series),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _stepTab(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _stepTab(1),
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
      child: Focus(focusNode: _focus, autofocus: true, child: child),
    );
  }

  /// The list and the entry. [splits] is the size whose split can be changed.
  Widget _page(BuildContext context, double width, WindowSize? splits) {
    final isBeside = _place == SheetPlace.beside;
    final isListHidden = _isListHidden;
    final listWidth = isBeside ? WindowSize.roomForList(context, width) : width;
    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // At the same place in the tree for every size, so that the list
          // stays where it is.
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: listWidth,
            child: ExcludeFocus(
              excluding: isListHidden,
              child: ExcludeSemantics(
                excluding: isListHidden,
                child: _content(
                  context,
                  TableSize.of(context, listWidth),
                  splits,
                ),
              ),
            ),
          ),
          if (isBeside)
            Positioned(
              right: ItemSheet.margin,
              top: ItemSheet.margin,
              bottom: ItemSheet.margin,
              width: ItemSheet.widthOf(context),
              child: _sheet(splits),
            ),
          if (isListHidden) _FadeIn(_sheet(splits)),
        ],
      ),
    );
  }

  Widget _sheet(WindowSize? splits) => ItemSheet(
    _state.selected,
    place: _place,
    today: _state.today,
    focus: _sheetFocus,
    onClose: () => _place == SheetPlace.beside && splits != null
        ? unawaited(_splitWindow(splits, isOn: false))
        : _state.close(),
    link: (
      onCopy: _withSelected(_copyLink),
      onPaste: _withSelected(_pasteLink),
      onOpen: _withSelected(_openLink),
      onConfirm: _withSelected(_confirmOpening),
      onCancel: _endQuestion,
    ),
    isAsking: _questionFor != null,
  );

  Widget _content(BuildContext context, TableSize size, WindowSize? splits) {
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
    final isSplit = _place == SheetPlace.beside;
    final split = splits == null
        ? null
        : GlyphButton(
            Glyph.split,
            label: AppLocalizations.of(context).splitWindow,
            size: isNarrow ? 40 : 32,
            isOn: isSplit,
            fillsGlyph: false,
            onPressed: () => unawaited(_splitWindow(splits, isOn: !isSplit)),
          );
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
            split: isNarrow ? null : split,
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
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        Flexible(
                          child: SortChoice(
                            tab: _state.tab,
                            sort: _state.sort,
                            onSort: _sortBy,
                          ),
                        ),
                        ?split,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              FocusTraversalGroup(
                child: GestureDetector(
                  onHorizontalDragEnd: isNarrow
                      ? (details) => _swipe(details.primaryVelocity ?? 0)
                      : null,
                  child: _list(context, size),
                ),
              ),
              if (_place == SheetPlace.above && _state.isOpen)
                Positioned(
                  right: ItemSheet.margin,
                  top: 0,
                  bottom: ItemSheet.margin,
                  width: ItemSheet.widthOf(context),
                  child: _FadeIn(_sheet(splits)),
                ),
            ],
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
      return EmptyView(title: texts.listNotRead, text: errorText(texts, error));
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
      onSelected: _pressRow,
    );
  }
}

/// Lets [child] appear. It goes away at once, because the user wants to go on
/// then.
class _FadeIn extends StatelessWidget {
  const _FadeIn(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(begin: 0, end: 1),
    duration: motionOf(context),
    builder: (context, opacity, child) =>
        Opacity(opacity: opacity, child: child),
    child: child,
  );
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
