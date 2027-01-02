import 'dart:async';

import 'package:flutter/foundation.dart';

/// What the user can do about a [Notice].
typedef NoticeAction = ({String label, String? keys, VoidCallback onPressed});

/// What the hint at the bottom of the window says (SPEC.md §7).
class Notice {
  const Notice(this.text, {this.action, this.isProblem = false});

  final String text;
  final NoticeAction? action;

  /// Stays until the user closes it or does something else, because they have
  /// to know about it.
  final bool isProblem;
}

/// Keeps the current [Notice]. There is only one at a time.
class NoticeBoard extends ChangeNotifier {
  static const _duration = Duration(seconds: 6);

  Notice? _current;
  Timer? _timer;
  bool _isDisposed = false;

  Notice? get current => _current;

  /// Does nothing if the window is gone by now.
  void show(Notice notice) {
    if (_isDisposed) return;
    _current = notice;
    hold(isHeld: false);
    notifyListeners();
  }

  void clear() {
    _timer?.cancel();
    if (_current == null) return;
    _current = null;
    notifyListeners();
  }

  /// The notice stays as long as the pointer or the focus is on it. After that,
  /// its time begins again.
  void hold({required bool isHeld}) {
    _timer?.cancel();
    if (isHeld || (_current?.isProblem ?? true)) return;
    _timer = Timer(_duration, clear);
  }

  @override
  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
