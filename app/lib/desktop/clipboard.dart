/// The only way to the clipboard (docs/SECURITY-CONCEPT.md §4.3).
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:movietracker/desktop/desktop_channel.dart';

/// Puts [text] into the clipboard and asks the system not to keep it anywhere
/// else. Returns false if it did not get there.
Future<bool> copyProtected(String text) async {
  try {
    return await desktopChannel.invokeMethod<bool>('copy', text) ?? false;
  } on PlatformException {
    return false;
  }
}

/// The text in the clipboard, or null if there is none. Only to be called when
/// the user pastes something.
///
/// Throws a [PlatformException] if another program does not let go of it.
Future<String?> readClipboard() async {
  for (var attempt = 1; ; attempt++) {
    try {
      return (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } on PlatformException {
      if (attempt == 10) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }
}

/// Stands between Flutter and the clipboard, for everything that Flutter does
/// there on its own.
class ClipboardGuard implements BinaryMessenger {
  const ClipboardGuard(this._system);

  final BinaryMessenger _system;

  /// To be called before anything else uses Flutter.
  static void install() => _GuardedBinding();

  @override
  Future<ByteData?>? send(String channel, ByteData? message) {
    final MethodChannel(:name, :codec) = SystemChannels.platform;
    if (channel != name) return _system.send(channel, message);
    final MethodCall(:method, :arguments) = codec.decodeMethodCall(message);
    return switch (method) {
      // Every field asks this when it appears and when the window gets the
      // focus. Under Linux, Flutter would read the whole text for the answer.
      'Clipboard.hasStrings' => Future.value(
        codec.encodeSuccessEnvelope({'value': true}),
      ),
      // No widget of the app does this, but nobody has to rely on it.
      'Clipboard.setData' =>
        copyProtected((arguments as Map<String, dynamic>)['text'] as String)
            .then(
              (isCopied) => isCopied
                  ? codec.encodeSuccessEnvelope(null)
                  : codec.encodeErrorEnvelope(code: 'not copied'),
            ),
      _ => _system.send(channel, message),
    };
  }

  @override
  void setMessageHandler(String channel, MessageHandler? handler) =>
      _system.setMessageHandler(channel, handler);

  @override
  Future<void> handlePlatformMessage(
    String channel,
    ByteData? data,
    PlatformMessageResponseCallback? callback,
  ) =>
      // ignore: deprecated_member_use, every messenger still has to have it
      _system.handlePlatformMessage(channel, data, callback);
}

class _GuardedBinding extends WidgetsFlutterBinding {
  @override
  BinaryMessenger createBinaryMessenger() =>
      ClipboardGuard(super.createBinaryMessenger());
}
