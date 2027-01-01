import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:movietracker/main_window/media_tab.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// What the main window shows. Starts with the same view every time, so that
/// nothing ever seems to be missing (SPEC.md §3.1).
class MainWindowState extends ChangeNotifier {
  MainWindowState(MediaLibrary library) {
    _subscription = library.watchItems().listen(
      (entries) => _update(() {
        _items = [for (final entry in entries) entry.item];
        _error = null;
      }),
      onError: (Object error) => _update(() => _error = error),
    );
  }

  late final StreamSubscription<List<TaggedItem>> _subscription;
  List<MediaItem>? _items;
  Object? _error;
  MediaType? _type;
  MediaTab _tab = MediaTab.watching;

  /// The number of media items in every tab.
  final _counts = <MediaTab, int>{};

  /// How far every tab is scrolled.
  final _offsets = <MediaTab, double>{};

  /// Whether the media items have been read.
  bool get isReady => _items != null;

  /// Why they could not be read.
  Object? get error => _error;

  /// Whether there is no media item at all, whatever is chosen.
  bool get isEmpty => _items?.isEmpty ?? true;

  /// Null if movies and series are shown together.
  MediaType? get type => _type;
  MediaTab get tab => _tab;

  /// Movies have no episodes to wait for.
  List<MediaTab> get tabs => [
    for (final tab in MediaTab.values)
      if (_type == null || (tab.status?.isAllowedFor(_type!) ?? true)) tab,
  ];

  /// The media items in the current tab.
  List<MediaItem> get visible => [
    for (final item in _items ?? const <MediaItem>[])
      if (_isIn(_tab, item)) item,
  ];

  int countOf(MediaTab tab) => _counts[tab] ?? 0;

  /// Where the list was when the user left the current tab.
  double get offset => _offsets[_tab] ?? 0;

  void showType(MediaType? type) {
    if (type == _type) return;
    _update(() {
      _type = type;
      if (!tabs.contains(_tab)) _tab = MediaTab.watching;
      // All lists are different now.
      _offsets.clear();
    });
  }

  /// [currentOffset] is how far the current tab is scrolled.
  void showTab(MediaTab tab, {required double currentOffset}) {
    if (tab == _tab) return;
    _update(() {
      _offsets[_tab] = currentOffset;
      _tab = tab;
    });
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }

  bool _isIn(MediaTab tab, MediaItem item) =>
      (_type == null || item.type == _type) &&
      (tab.status == null || item.status == tab.status);

  void _update(VoidCallback change) {
    change();
    _counts.clear();
    for (final item in _items ?? const <MediaItem>[]) {
      for (final tab in MediaTab.values) {
        if (_isIn(tab, item)) _counts[tab] = countOf(tab) + 1;
      }
    }
    notifyListeners();
  }
}
