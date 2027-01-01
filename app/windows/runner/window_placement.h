#ifndef RUNNER_WINDOW_PLACEMENT_H_
#define RUNNER_WINDOW_PLACEMENT_H_

#include <windows.h>

#include <optional>

// Where a window is and how large it is while it is not maximized.
struct WindowPlacement {
  // Upper left corner in the pixels of the screens. Without one, the window
  // goes to the middle of the main screen.
  std::optional<POINT> origin;

  // The content without title bar and border, in logical pixels. The default
  // is for the first start (SPEC.md §12.1).
  double width = 1280;
  double height = 800;

  bool is_maximized = false;
};

WindowPlacement ReadPlacement(HWND window);

// Moves |window| and makes it at most as large as its screen. Leaves it to the
// caller to maximize it, because that would also show it.
void ApplyPlacement(HWND window, const WindowPlacement& placement);

// The smallest size of |window| with title bar and border.
POINT MinimumSize(HWND window);

#endif  // RUNNER_WINDOW_PLACEMENT_H_
