import 'package:flutter/services.dart';

/// Hands texts to other programs. The other side is in the runners, see
/// `desktop_channel.cpp` and `desktop_channel.cc`.
const desktopChannel = MethodChannel('movietracker/desktop');
