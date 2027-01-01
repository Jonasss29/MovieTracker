import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Where the window is and how large it is while it is not maximized.
@immutable
class WindowPlacement {
  const WindowPlacement({
    required this.width,
    required this.height,
    this.left,
    this.top,
    this.isMaximized = false,
  });

  /// Reads what [encode] has written. Null if it is anything else.
  static WindowPlacement? tryDecode(String? text) {
    try {
      return WindowPlacement.fromMap(jsonDecode(text!) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  factory WindowPlacement.fromMap(Map<Object?, Object?> map) => WindowPlacement(
    left: map['left'] as int?,
    top: map['top'] as int?,
    width: (map['width']! as num).toDouble(),
    height: (map['height']! as num).toDouble(),
    isMaximized: map['maximized']! as bool,
  );

  /// Upper left corner in the pixels of the system. Null if the system keeps it
  /// to itself, as Wayland does.
  final int? left;
  final int? top;

  /// The content without title bar and border, in logical pixels.
  final double width;
  final double height;
  final bool isMaximized;

  Map<String, Object?> toMap() => {
    'left': left,
    'top': top,
    'width': width,
    'height': height,
    'maximized': isMaximized,
  };

  String encode() => jsonEncode(toMap());
}

/// What the app asks of the window around it. The other side is in the runners,
/// see `window_channel.cpp` and `my_application.cc`.
class SystemWindow {
  SystemWindow() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'lessMotion') {
        _lessMotion.value = call.arguments as bool;
      }
    });
  }

  static const _channel = MethodChannel('movietracker/window');

  final _lessMotion = ValueNotifier(false);

  /// Whether the user has asked Windows for less motion. Flutter only passes it
  /// on under Linux.
  ValueListenable<bool> get lessMotion => _lessMotion;

  Future<void> readLessMotion() async => _lessMotion.value =
      await _channel.invokeMethod<bool>('lessMotion') ?? false;

  /// Paints the title bar, where the system allows it.
  Future<void> paintTitleBar({
    required Color background,
    required Color text,
  }) => _channel.invokeMethod('titleBar', {
    'background': background.toARGB32() & 0xFFFFFF,
    'text': text.toARGB32() & 0xFFFFFF,
  });

  /// Moves the window. If [placement] is outside of all screens, the window goes
  /// to the middle of the main one, and it never gets larger than its screen.
  Future<void> place(WindowPlacement placement) =>
      _channel.invokeMethod('place', placement.toMap());

  Future<WindowPlacement> placement() async => WindowPlacement.fromMap(
    (await _channel.invokeMapMethod<Object?, Object?>('placement'))!,
  );
}
