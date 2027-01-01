#include "window_channel.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>

#include <utility>

#include "window_placement.h"

namespace {

using flutter::EncodableMap;
using flutter::EncodableValue;

// Since Windows 11. Older versions refuse them and keep their dark title bar.
constexpr DWORD kBorderColor = 34;
constexpr DWORD kCaptionColor = 35;
constexpr DWORD kTextColor = 36;

const EncodableValue& Get(const EncodableMap& map, const char* key) {
  return map.at(EncodableValue(key));
}

bool IsLessMotion() {
  BOOL has_animations = TRUE;
  ::SystemParametersInfo(SPI_GETCLIENTAREAANIMATION, 0, &has_animations, 0);
  return !has_animations;
}

void PaintTitleBar(HWND window, const EncodableMap& colors) {
  const auto color = [&colors](const char* key) {
    const int64_t rgb = Get(colors, key).LongValue();
    return RGB((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF);
  };
  const COLORREF background = color("background");
  const COLORREF text = color("text");
  ::DwmSetWindowAttribute(window, kCaptionColor, &background,
                          sizeof(background));
  ::DwmSetWindowAttribute(window, kBorderColor, &background,
                          sizeof(background));
  ::DwmSetWindowAttribute(window, kTextColor, &text, sizeof(text));
}

WindowPlacement ToPlacement(const EncodableMap& map) {
  WindowPlacement placement;
  if (!Get(map, "left").IsNull() && !Get(map, "top").IsNull()) {
    placement.origin = POINT{static_cast<LONG>(Get(map, "left").LongValue()),
                             static_cast<LONG>(Get(map, "top").LongValue())};
  }
  placement.width = std::get<double>(Get(map, "width"));
  placement.height = std::get<double>(Get(map, "height"));
  placement.is_maximized = std::get<bool>(Get(map, "maximized"));
  return placement;
}

EncodableValue FromPlacement(const WindowPlacement& placement) {
  return EncodableValue(EncodableMap{
      {EncodableValue("left"), EncodableValue(placement.origin->x)},
      {EncodableValue("top"), EncodableValue(placement.origin->y)},
      {EncodableValue("width"), EncodableValue(placement.width)},
      {EncodableValue("height"), EncodableValue(placement.height)},
      {EncodableValue("maximized"), EncodableValue(placement.is_maximized)},
  });
}

}  // namespace

WindowChannel::WindowChannel(HWND window, flutter::BinaryMessenger* messenger)
    : window_(window),
      channel_(messenger, "movietracker/window",
               &flutter::StandardMethodCodec::GetInstance()) {
  channel_.SetMethodCallHandler([this](const auto& call, auto result) {
    OnCall(call, std::move(result));
  });
}

void WindowChannel::Show() {
  ::ShowWindow(window_,
               is_maximized_at_start_ ? SW_SHOWMAXIMIZED : SW_SHOWNORMAL);
}

void WindowChannel::OnSettingChange(WPARAM setting) {
  if (setting == SPI_SETCLIENTAREAANIMATION) {
    channel_.InvokeMethod("lessMotion",
                          std::make_unique<Value>(IsLessMotion()));
  }
}

void WindowChannel::OnCall(
    const flutter::MethodCall<Value>& call,
    std::unique_ptr<flutter::MethodResult<Value>> result) {
  const auto* arguments = std::get_if<EncodableMap>(call.arguments());
  if (call.method_name() == "lessMotion") {
    result->Success(Value(IsLessMotion()));
  } else if (call.method_name() == "placement") {
    result->Success(FromPlacement(ReadPlacement(window_)));
  } else if (call.method_name() == "titleBar" && arguments) {
    PaintTitleBar(window_, *arguments);
    result->Success();
  } else if (call.method_name() == "place" && arguments) {
    const WindowPlacement placement = ToPlacement(*arguments);
    ApplyPlacement(window_, placement);
    if (!::IsWindowVisible(window_)) {
      is_maximized_at_start_ = placement.is_maximized;
    } else if (placement.is_maximized) {
      ::ShowWindow(window_, SW_MAXIMIZE);
    }
    result->Success();
  } else {
    result->NotImplemented();
  }
}
