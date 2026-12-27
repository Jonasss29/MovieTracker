import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// What the probe asks of the window around it. The other side lives in the runners, no package is involved.
abstract final class SystemWindow {
  static const _channel = MethodChannel('probe/window');

  /// Flutter does not pass on the Windows setting for less motion, so the runner reports it.
  static final lessMotion = ValueNotifier(false);

  static Future<void> listen() async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'lessMotion') lessMotion.value = call.arguments as bool;
    });
    lessMotion.value = await _ask<bool>('lessMotion') ?? false;
  }

  static Future<void> setTitleBar(Color background, Color text) => _ask<void>('titleBar', {'background': background.toARGB32() & 0xFFFFFF, 'text': text.toARGB32() & 0xFFFFFF});
  static Future<void> setClientSize(Size s) => _ask<void>('clientSize', {'width': s.width, 'height': s.height});

  /// The first picture is there, so the window may appear.
  static Future<void> ready() => _ask<void>('ready');

  static Future<T?> _ask<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null; // tests, or a runner without this part
    }
  }
}
