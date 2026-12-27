#include "flutter_window.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>

#include <cmath>
#include <optional>

#include "flutter/generated_plugin_registrant.h"

namespace {

// Windows 11 only. Older versions refuse the attributes and keep their dark
// title bar.
constexpr DWORD kCaptionColor = 35;
constexpr DWORD kTextColor = 36;
constexpr DWORD kBorderColor = 34;

// A cloaked window exists and is painted, but is not on the screen yet.
void Cloak(HWND window, BOOL on) {
  ::DwmSetWindowAttribute(window, DWMWA_CLOAK, &on, sizeof(on));
}

bool LessMotion() {
  BOOL animations = TRUE;
  ::SystemParametersInfo(SPI_GETCLIENTAREAANIMATION, 0, &animations, 0);
  return !animations;
}

COLORREF ToColorRef(const flutter::EncodableValue& rgb) {
  const int v = std::get<int32_t>(rgb);
  return RGB((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF);
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  // The template shows the window before its first picture has arrived, which
  // is a white flash. It stays hidden until lib/main.dart reports "ready".
  if (!::GetEnvironmentVariableW(L"PROBE_FLASH", nullptr, 0)) {
    Cloak(GetHandle(), TRUE);
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  ListenToChannel();
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::ListenToChannel() {
  using flutter::EncodableMap;
  using flutter::EncodableValue;
  channel_ = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      flutter_controller_->engine()->messenger(), "probe/window",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    const HWND window = GetHandle();
    if (call.method_name() == "lessMotion") {
      return result->Success(EncodableValue(LessMotion()));
    }
    if (call.method_name() == "ready") {
      Cloak(window, FALSE);
      return result->Success();
    }
    const auto* arguments = std::get_if<EncodableMap>(call.arguments());
    if (!arguments) {
      return result->NotImplemented();
    }
    if (call.method_name() == "titleBar") {
      const COLORREF background =
          ToColorRef(arguments->at(EncodableValue("background")));
      const COLORREF text = ToColorRef(arguments->at(EncodableValue("text")));
      const HRESULT painted = ::DwmSetWindowAttribute(
          window, kCaptionColor, &background, sizeof(background));
      ::DwmSetWindowAttribute(window, kBorderColor, &background,
                              sizeof(background));
      ::DwmSetWindowAttribute(window, kTextColor, &text, sizeof(text));
      return result->Success(EncodableValue(SUCCEEDED(painted)));
    }
    if (call.method_name() == "clientSize") {
      const UINT dpi = ::GetDpiForWindow(window);
      const auto pixels = [&](const char* key) {
        return std::lround(
            std::get<double>(arguments->at(EncodableValue(key))) * dpi / 96);
      };
      RECT frame{0, 0, pixels("width"), pixels("height")};
      ::AdjustWindowRectExForDpi(&frame, WS_OVERLAPPEDWINDOW, FALSE, 0, dpi);
      ::SetWindowPos(window, nullptr, 0, 0, frame.right - frame.left,
                     frame.bottom - frame.top,
                     SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
      return result->Success();
    }
    result->NotImplemented();
  });
}

void FlutterWindow::OnDestroy() {
  channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_SETTINGCHANGE:
      if (channel_ && wparam == SPI_SETCLIENTAREAANIMATION) {
        channel_->InvokeMethod(
            "lessMotion",
            std::make_unique<flutter::EncodableValue>(LessMotion()));
      }
      break;
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
