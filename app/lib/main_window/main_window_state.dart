import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:movietracker/main_window/media_tab.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// What the main window shows. Starts with the same view every time, so that
/// nothing ever seems to be missing (SPEC.md §3.1).
class MainWindowState extends ChangeNotifier {
  MainWindowState(this._library) : _today = _library.today {
    _subscription = _library.watchItems().listen(
      _receive,
      onError: (Object error) {
        _error = error;
        notifyListeners();
      },
    );
    // A timer until midnight would be late after the computer has slept.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => _checkDay());
  }

  final MediaLibrary _library;
  late final StreamSubscription<List<TaggedItem>> _subscription;
  late final Timer _clock;

  List<TaggedItem>? _entries;
  Object? _error;
  Day _today;
  ItemFilter _filter = const ItemFilter();
  MediaTab _tab = MediaTab.watching;
  final _views = {for (final tab in MediaTab.values) tab: _TabView()};

  /// Of all entries, not only the ones in the current tab.
  late FixedOrder _order;
  List<TaggedItem> _visible = const [];
  final _counts = <MediaTab, int>{};

  bool _isOpen = false;
  bool _isBeside = false;

  /// What to select instead of an entry outside the list as soon as that one
  /// is closed.
  String? _selectedBefore;

  /// An entry that has just been created, until the list has it.
  ({String id, Completer<bool> isShown})? _created;

  /// All of them, whatever is chosen. Empty until they have been read.
  List<TaggedItem> get entries => _entries ?? const [];

  /// Whether the entries have been read.
  bool get isReady => _entries != null;

  /// Why they could not be read.
  Object? get error => _error;

  /// Whether there is no entry at all, whatever is chosen.
  bool get isEmpty => entries.isEmpty;

  Day get today => _today;
  ItemFilter get filter => _filter;
  MediaTab get tab => _tab;

  /// Movies have no episodes to wait for.
  List<MediaTab> get tabs => [
    for (final tab in MediaTab.values)
      if (_filter.type == null ||
          (tab.status?.isAllowedFor(_filter.type!) ?? true))
        tab,
  ];

  /// How many entries a tab has after the filter.
  int countOf(MediaTab tab) => _counts[tab] ?? 0;

  /// The entries in the current tab, in the order of the list.
  List<TaggedItem> get visible => _visible;

  /// Whether the current tab is only empty because of the filter.
  bool get isFilteredOut => _visible.isEmpty && entries.any(_tab.contains);

  List<Tag> get tags => usedTags(entries);

  ItemSort get sort => _view.sort ?? _tab.sort;

  /// Null if the current tab is empty.
  String? get selectedId => _view.selectedId;

  /// The same as a whole. While it is open, it may be missing in the current
  /// tab.
  TaggedItem? get selected => switch (selectedId) {
    null => null,
    final id => entryWith(id),
  };

  /// Null if there is none with this [id].
  TaggedItem? entryWith(String id) =>
      entries.where((entry) => entry.item.id == id).firstOrNull;

  /// Completes as soon as there is another version of the entry [before], which
  /// has just been changed.
  Future<void> changeOf(TaggedItem before) {
    bool isThere() =>
        _error != null || !identical(entryWith(before.item.id), before);
    if (isThere()) return Future.value();
    final hasChanged = Completer<void>();
    void check() {
      if (!isThere()) return;
      removeListener(check);
      hasChanged.complete();
    }

    addListener(check);
    return hasChanged.future;
  }

  /// Whether the user has opened the selected entry. It also is to be seen
  /// without that if it has its place next to the list.
  bool get isOpen => _isOpen && selected != null;

  /// Whether the selected entry has its place next to the list. There it stays
  /// even if it leaves the tab, so that the user can go on with it
  /// (SPEC.md §3.3).
  ///
  /// Follows from the size of the window, so it changes while that one is being
  /// built and tells nobody.
  set isBeside(bool value) {
    if (value == _isBeside) return;
    _isBeside = value;
    if (!value && !_isOpen) _closeEntry();
  }

  /// Less than 0 if the current tab does not show the selected entry.
  int get selectedIndex =>
      _visible.indexWhere((entry) => entry.item.id == selectedId);

  /// The row the list began with when the user left the current tab. Counted
  /// in rows, because their height depends on the window.
  double get topRow => _view.topRow;

  _TabView get _view => _views[_tab]!;

  /// The list begins with its first entry again, also in all other tabs.
  void showOnly(ItemFilter filter) {
    _closeEntry();
    _filter = filter;
    if (!tabs.contains(_tab)) _tab = MediaTab.watching;
    for (final view in _views.values) {
      view.reset();
    }
    _count();
    _sortAgain();
  }

  /// The list begins with its first entry again.
  void sortBy(ItemSort sort) {
    _closeEntry();
    _view
      ..sort = sort
      ..reset();
    _sortAgain();
  }

  /// [currentRow] is the one the list begins with in the current tab.
  void showTab(MediaTab tab, {required double currentRow}) {
    if (tab == _tab) return;
    _closeEntry();
    _view.topRow = currentRow;
    _tab = tab;
    _sortAgain();
  }

  void select(String id) {
    if (id == selectedId) return;
    _view.selectedId = id;
    notifyListeners();
  }

  /// Opens the entry [id], even if the current tab does not show it.
  void open(String id) {
    if (_isOpen && id == selectedId) return;
    if (selectedIndex >= 0) _selectedBefore = selectedId;
    _isOpen = true;
    _view.selectedId = id;
    notifyListeners();
  }

  void close() {
    if (!_isOpen) return;
    _closeEntry();
    notifyListeners();
  }

  /// Without the entry, only one in the list can be selected.
  void _closeEntry() {
    _isOpen = false;
    if (selectedIndex >= 0) return;
    _view.selectedId = _selectedBefore;
    if (selectedIndex < 0) _view.selectedId = _visible.firstOrNull?.item.id;
  }

  /// Selects the entry that is [by] rows further down, or the last one on the
  /// way there.
  void moveSelection(int by) {
    if (_visible.isEmpty) return;
    var index = selectedIndex;
    if (index < 0) {
      // Goes on from where the entry would be. What is there now is the next
      // one.
      final place = _order
          .arrange([..._visible, ?selected])
          .indexWhere((entry) => entry.item.id == selectedId);
      index = by > 0 ? place - 1 : place;
    }
    index = (index + by).clamp(0, _visible.length - 1);
    select(_visible[index].item.id);
  }

  /// Selects the entry [id], which has just been created, as soon as the list
  /// has it. Completes with false if the current tab does not show it.
  Future<bool> selectCreated(String id) {
    final isShown = Completer<bool>();
    _created = (id: id, isShown: isShown);
    _lookForCreated();
    notifyListeners();
    return isShown.future;
  }

  void _lookForCreated() {
    final created = _created;
    if (created == null) return;
    bool isIt(TaggedItem entry) => entry.item.id == created.id;
    if (!entries.any(isIt)) return;
    _created = null;
    final isShown = _visible.any(isIt);
    if (isShown) _view.selectedId = created.id;
    created.isShown.complete(isShown);
  }

  @override
  void dispose() {
    _clock.cancel();
    unawaited(_subscription.cancel());
    super.dispose();
  }

  void _receive(List<TaggedItem> entries) {
    final isFirst = _entries == null;
    final before = _visible;
    _entries = entries;
    _error = null;
    _today = _library.today;
    _count();
    if (isFirst) return _sortAgain();
    // No row moves away from below the pointer while the user changes entries.
    _arrange();
    _keepSelection(before);
    _lookForCreated();
    notifyListeners();
  }

  void _checkDay() {
    final today = _library.today;
    if (today == _today) return;
    _today = today;
    notifyListeners();
  }

  void _count() {
    _counts.clear();
    for (final entry in entries.where(_filter.allows)) {
      for (final tab in MediaTab.values) {
        if (tab.contains(entry)) _counts[tab] = countOf(tab) + 1;
      }
    }
  }

  void _sortAgain() {
    _order = FixedOrder(entries, sort);
    _arrange();
    if (selectedIndex < 0) {
      _view
        ..reset()
        ..selectedId = _visible.firstOrNull?.item.id;
    }
    notifyListeners();
  }

  void _arrange() => _visible = _order.arrange([
    for (final entry in entries)
      if (_tab.contains(entry) && _filter.allows(entry)) entry,
  ]);

  /// If the selected entry has left the tab, the next one takes its place. An
  /// open one stays as long as it exists, as does the one next to the list.
  void _keepSelection(List<TaggedItem> before) {
    if (selectedIndex >= 0) return;
    final ids = [for (final entry in before) entry.item.id];
    final place = ids.indexOf(selectedId ?? '');
    final remaining = {for (final entry in _visible) entry.item.id};
    final next = [
      if (place >= 0) ...ids.skip(place),
      if (place >= 0) ...ids.take(place).toList().reversed,
      ...remaining,
    ].where(remaining.contains).firstOrNull;
    if (selected != null && (_isOpen || _isBeside)) {
      if (place >= 0) _selectedBefore = next;
      return;
    }
    _isOpen = false;
    _view.selectedId = next;
  }
}

/// What a tab remembers until the app is closed (SPEC.md §3.3).
class _TabView {
  /// Null if it is the one of the tab.
  ItemSort? sort;
  String? selectedId;
  double topRow = 0;

  /// Goes back to the first entry.
  void reset() {
    selectedId = null;
    topRow = 0;
  }
}
