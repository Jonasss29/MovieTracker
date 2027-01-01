import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:movietracker/window/system_window.dart';

/// Stands in for the window of the system, which tests do not have.
class FakeWindow implements SystemWindow {
  @override
  final ValueNotifier<bool> lessMotion = ValueNotifier(false);

  /// What the system would report.
  WindowPlacement current = const WindowPlacement(width: 1280, height: 800);

  /// Where the app has moved the window to.
  WindowPlacement? placedAt;

  Color? titleBar;

  /// Thrown by everything that has to do with the placement.
  Object? error;

  @override
  Future<void> readLessMotion() async {}

  @override
  Future<void> paintTitleBar({
    required Color background,
    required Color text,
  }) async => titleBar = background;

  @override
  Future<void> place(WindowPlacement placement) async {
    if (error case final error?) throw error;
    placedAt = placement;
  }

  @override
  Future<WindowPlacement> placement() async =>
      error == null ? current : throw error!;
}
