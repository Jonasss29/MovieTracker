#ifndef RUNNER_DESKTOP_CHANNEL_H_
#define RUNNER_DESKTOP_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

// Hands texts to other programs: to the clipboard and to the browser. The other
// side is in lib/desktop/.
class DesktopChannel {
 public:
  DesktopChannel(HWND window, flutter::BinaryMessenger* messenger);

 private:
  flutter::MethodChannel<flutter::EncodableValue> channel_;
};

#endif  // RUNNER_DESKTOP_CHANNEL_H_
