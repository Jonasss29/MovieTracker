import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/desktop/desktop_channel.dart';

/// Stands in for the clipboard and the browser of the system and for the runner,
/// which tests do not have.
class FakeClipboard {
  FakeClipboard(TestWidgetsFlutterBinding binding) {
    final messenger = binding.defaultBinaryMessenger;
    void answer(
      MethodChannel channel,
      Future<Object?>? Function(MethodCall call)? handler,
    ) => messenger.setMockMethodCallHandler(channel, handler);

    answer(desktopChannel, (call) async {
      final argument = call.arguments as String;
      switch (call.method) {
        case 'copy' when !isBlocked:
          text = argument;
          return true;
        case 'openLink' when hasBrowser:
          opened.add(argument);
          return true;
      }
      return false;
    });
    answer(SystemChannels.platform, (call) async {
      switch (call.method) {
        case 'Clipboard.setData':
          fail('This would end up in the history of Windows');
        case 'Clipboard.hasStrings':
          return {'value': true};
        case 'Clipboard.getData':
          if (isBlocked) throw PlatformException(code: 'blocked');
          return text == null ? null : {'text': text};
      }
      return null;
    });
    addTearDown(() {
      answer(desktopChannel, null);
      answer(SystemChannels.platform, null);
    });
  }

  String? text;

  /// Whether another program does not let go of it.
  bool isBlocked = false;

  /// The links that the browser has got.
  final opened = <String>[];
  bool hasBrowser = true;
}
