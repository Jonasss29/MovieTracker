#include "window_placement.h"

#include <flutter_windows.h>

#include <algorithm>
#include <cmath>

namespace {

// SPEC.md §12.1.
constexpr double kMinimumWidth = 400;
constexpr double kMinimumHeight = 560;

// So much of the title bar has to be on a screen that the user can grab it.
constexpr LONG kTitleBarWidth = 48;
constexpr LONG kTitleBarHeight = 24;

double Scale(UINT dpi) { return dpi / 96.0; }

// What title bar and border add to the content.
SIZE FrameSize(HWND window, UINT dpi) {
  RECT frame{};
  ::AdjustWindowRectExForDpi(
      &frame, static_cast<DWORD>(::GetWindowLongPtr(window, GWL_STYLE)), FALSE,
      static_cast<DWORD>(::GetWindowLongPtr(window, GWL_EXSTYLE)), dpi);
  return {frame.right - frame.left, frame.bottom - frame.top};
}

SIZE OuterSize(HWND window, double width, double height, UINT dpi) {
  const SIZE frame = FrameSize(window, dpi);
  return {std::lround(width * Scale(dpi)) + frame.cx,
          std::lround(height * Scale(dpi)) + frame.cy};
}

MONITORINFO MonitorInfo(HMONITOR monitor) {
  MONITORINFO info{sizeof(MONITORINFO)};
  ::GetMonitorInfo(monitor, &info);
  return info;
}

}  // namespace

WindowPlacement ReadPlacement(HWND window) {
  WINDOWPLACEMENT placement{sizeof(WINDOWPLACEMENT)};
  ::GetWindowPlacement(window, &placement);

  // Unlike all other functions, this one leaves out a taskbar at the left or at
  // the top.
  RECT outer = placement.rcNormalPosition;
  const MONITORINFO monitor =
      MonitorInfo(::MonitorFromRect(&outer, MONITOR_DEFAULTTONEAREST));
  ::OffsetRect(&outer, monitor.rcWork.left - monitor.rcMonitor.left,
               monitor.rcWork.top - monitor.rcMonitor.top);

  const UINT dpi = ::GetDpiForWindow(window);
  const SIZE frame = FrameSize(window, dpi);
  const bool was_maximized =
      ::IsIconic(window) && (placement.flags & WPF_RESTORETOMAXIMIZED);
  return {POINT{outer.left, outer.top},
          (outer.right - outer.left - frame.cx) / Scale(dpi),
          (outer.bottom - outer.top - frame.cy) / Scale(dpi),
          ::IsZoomed(window) || was_maximized};
}

void ApplyPlacement(HWND window, const WindowPlacement& placement) {
  const auto dpi_of = [](HMONITOR monitor) {
    return FlutterDesktopGetDpiForMonitor(monitor);
  };

  HMONITOR monitor = nullptr;
  if (placement.origin) {
    const POINT origin = *placement.origin;
    const SIZE size = OuterSize(
        window, placement.width, placement.height,
        dpi_of(::MonitorFromPoint(origin, MONITOR_DEFAULTTONEAREST)));
    const RECT title_bar{origin.x + kTitleBarWidth, origin.y,
                         origin.x + size.cx - kTitleBarWidth,
                         origin.y + kTitleBarHeight};
    monitor = ::MonitorFromRect(&title_bar, MONITOR_DEFAULTTONULL);
  }
  const bool is_centered = monitor == nullptr;
  if (is_centered) {
    monitor = ::MonitorFromPoint({0, 0}, MONITOR_DEFAULTTOPRIMARY);
  }

  const RECT screen = MonitorInfo(monitor).rcWork;
  const LONG screen_width = screen.right - screen.left;
  const LONG screen_height = screen.bottom - screen.top;
  const UINT dpi = dpi_of(monitor);
  SIZE size = OuterSize(window, placement.width, placement.height, dpi);
  POINT origin = placement.origin.value_or(POINT{});
  if (is_centered || size.cx > screen_width) {
    size.cx = std::min(size.cx, screen_width);
    origin.x = screen.left + (screen_width - size.cx) / 2;
  }
  if (is_centered || size.cy > screen_height) {
    size.cy = std::min(size.cy, screen_height);
    origin.y = screen.top + (screen_height - size.cy) / 2;
  }

  // On a screen with another scale, the system changes the size during the
  // first move.
  const bool is_other_scale = ::GetDpiForWindow(window) != dpi;
  for (int i = 0; i < (is_other_scale ? 2 : 1); i++) {
    ::SetWindowPos(window, nullptr, origin.x, origin.y, size.cx, size.cy,
                   SWP_NOZORDER | SWP_NOACTIVATE);
  }
}

POINT MinimumSize(HWND window) {
  const SIZE size = OuterSize(window, kMinimumWidth, kMinimumHeight,
                              ::GetDpiForWindow(window));
  return {size.cx, size.cy};
}
