import 'package:flutter/widgets.dart';
import 'package:movietracker/design/scaling.dart';
import 'package:movietracker/item_sheet/item_sheet.dart';
import 'package:movietracker/main_window/table_size.dart';
import 'package:movietracker_core/movietracker_core.dart';

/// Where the entry goes in a window (docs/design/DESIGN.md §3). What the list
/// looks like depends on the room that is left for it, see [TableSize].
enum WindowSize {
  wide(Setting.splitWide),
  medium(Setting.splitMedium),

  /// The entry fills the whole window.
  narrow(null);

  const WindowSize(this._split);

  /// Large text needs more room, as in [TableSize.of].
  factory WindowSize.of(BuildContext context, double width) =>
      switch (width / textScaleOf(context)) {
        >= 1000 => wide,
        >= 640 => medium,
        _ => narrow,
      };

  /// Remembers whether this size is split. Null if it never can be.
  final Setting? _split;

  /// Whether a window of this [width] can have the list and the entry next to
  /// each other. The list needs as much room as in the smallest window.
  bool canSplit(BuildContext context, double width) =>
      this != narrow &&
      roomForList(context, width) >= 400 * textScaleOf(context);

  /// What a window of this [width] leaves for the list when it is split.
  static double roomForList(BuildContext context, double width) =>
      width - ItemSheet.widthOf(context) - ItemSheet.margin;
}

/// Whether the entry stays next to the list (SPEC.md §3.1). The user decides
/// that for every [WindowSize].
class WindowSplit {
  WindowSplit(this._library);

  final MediaLibrary _library;

  /// In a wide window, the list alone has more room than it needs.
  final _isOn = {WindowSize.wide: true, WindowSize.medium: false};

  bool isOnIn(WindowSize size) => _isOn[size] ?? false;

  /// To be called before the window appears, so that nothing moves.
  Future<void> read() async {
    for (final size in WindowSize.values) {
      final setting = size._split;
      if (setting == null) continue;
      final isOn = bool.tryParse(await _library.setting(setting) ?? '');
      if (isOn != null) _isOn[size] = isOn;
    }
  }

  /// Counts right away, even if it cannot be saved.
  Future<void> change(WindowSize size, {required bool isOn}) async {
    final setting = size._split;
    if (setting == null) return;
    _isOn[size] = isOn;
    await _library.saveSetting(setting, '$isOn');
  }
}
