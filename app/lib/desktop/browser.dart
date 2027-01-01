import 'package:flutter/services.dart';
import 'package:movietracker/desktop/desktop_channel.dart';

/// Opens the [link] in the browser that the user has chosen in the system. Only
/// to be called when the user wants that (docs/SECURITY-CONCEPT.md §4.5).
///
/// Returns false if the system has refused it. Whether a page appears, nobody
/// tells the app.
Future<bool> openInBrowser(String link) async {
  try {
    return await desktopChannel.invokeMethod<bool>('openLink', link) ?? false;
  } on PlatformException {
    return false;
  }
}
