#ifndef RUNNER_WINDOW_CHANNEL_H_
#define RUNNER_WINDOW_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>

// Does what the app asks of the window around it. The other side is in
// lib/window/system_window.dart.
class WindowChannel {
 public:
  WindowChannel(HWND window, flutter::BinaryMessenger* messenger);

  // Shows the window for the first time, maximized if the app wants that.
  void Show();

  // To be called when Windows reports that |setting| has changed.
  void OnSettingChange(WPARAM setting);

 private:
  using Value = flutter::EncodableValue;

  void OnCall(const flutter::MethodCall<Value>& call,
              std::unique_ptr<flutter::MethodResult<Value>> result);

  HWND window_;
  bool is_maximized_at_start_ = false;
  flutter::MethodChannel<Value> channel_;
};

#endif  // RUNNER_WINDOW_CHANNEL_H_
