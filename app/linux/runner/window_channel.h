#ifndef RUNNER_WINDOW_CHANNEL_H_
#define RUNNER_WINDOW_CHANNEL_H_

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

// Gives |window| its size for the first start and does what the app asks of it
// from then on. The other side is in lib/window/system_window.dart.
void window_channel_connect(GtkWindow* window, FlView* view);

#endif  // RUNNER_WINDOW_CHANNEL_H_
