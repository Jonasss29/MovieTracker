#include "window_channel.h"

#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include <algorithm>

namespace {

// SPEC.md §12.1.
constexpr gint kFirstWidth = 1280;
constexpr gint kFirstHeight = 800;
constexpr gint kMinimumWidth = 400;
constexpr gint kMinimumHeight = 560;

// So much of the title bar has to be on a screen that the user can grab it.
constexpr gint kTitleBarWidth = 48;
constexpr gint kTitleBarHeight = 24;

// Lives as long as the app, so it is never released.
struct WindowState {
  GtkWindow* window;
  GtkCssProvider* style;
  // While the window is not maximized.
  GdkRectangle normal;
  // Where the window should be.
  GdkPoint target;
};

// Wayland keeps the position to itself.
gboolean has_position() {
#ifdef GDK_WINDOWING_X11
  return GDK_IS_X11_DISPLAY(gdk_display_get_default());
#else
  return FALSE;
#endif
}

gboolean configure_cb(GtkWidget*, GdkEvent*, gpointer user_data) {
  auto* state = static_cast<WindowState*>(user_data);
  if (!gtk_window_is_maximized(state->window)) {
    gtk_window_get_position(state->window, &state->normal.x, &state->normal.y);
    gtk_window_get_size(state->window, &state->normal.width,
                        &state->normal.height);
  }
  return FALSE;
}

// Some window managers forget the position if the size changes as well before
// the window is visible. Everywhere else this changes nothing.
gboolean map_cb(GtkWidget* window, GdkEvent*, gpointer user_data) {
  const auto* state = static_cast<WindowState*>(user_data);
  // A minimized window that comes back has to stay where it was.
  g_signal_handlers_disconnect_by_func(
      window, reinterpret_cast<gpointer>(map_cb), user_data);
  if (!gtk_window_is_maximized(state->window)) {
    // GTK itself would do nothing, because it has asked for this before.
    gdk_window_move(gtk_widget_get_window(window), state->target.x,
                    state->target.y);
  }
  return FALSE;
}

// Without a |position|, or if it is outside of all screens, the window goes to
// the middle.
void place(WindowState* state, gint width, gint height,
           const GdkPoint* position) {
  GdkDisplay* display = gdk_display_get_default();
  GdkMonitor* monitor = nullptr;
  if (position != nullptr) {
    const GdkRectangle title_bar = {position->x + kTitleBarWidth, position->y,
                                    std::max(width - 2 * kTitleBarWidth, 1),
                                    kTitleBarHeight};
    for (int i = 0; i < gdk_display_get_n_monitors(display); i++) {
      GdkRectangle screen;
      gdk_monitor_get_workarea(gdk_display_get_monitor(display, i), &screen);
      if (gdk_rectangle_intersect(&screen, &title_bar, nullptr)) {
        monitor = gdk_display_get_monitor(display, i);
      }
    }
  }
  const gboolean is_centered = monitor == nullptr;
  if (is_centered) {
    // Not every desktop names one of its screens the main one.
    monitor = gdk_display_get_primary_monitor(display);
    if (monitor == nullptr) monitor = gdk_display_get_monitor(display, 0);
  }
  if (monitor == nullptr) return;

  GdkRectangle screen;
  gdk_monitor_get_workarea(monitor, &screen);
  width = std::min(width, screen.width);
  height = std::min(height, screen.height);
  state->target = is_centered
                      ? GdkPoint{screen.x + (screen.width - width) / 2,
                                 screen.y + (screen.height - height) / 2}
                      : *position;
  gtk_window_resize(state->window, width, height);
  gtk_window_move(state->window, state->target.x, state->target.y);
}

// Only works where the app draws the title bar itself (GNOME, Wayland).
// Elsewhere the desktop decides.
void paint_title_bar(GtkCssProvider* style, int background, int text) {
  g_autofree gchar* css = g_strdup_printf(
      "headerbar, headerbar:backdrop { background: #%06x; color: #%06x;"
      " border: none; box-shadow: none; text-shadow: none; }"
      "headerbar .title { font-weight: normal; }"
      "headerbar button, headerbar button:backdrop { color: #%06x; }",
      background, text, text);
  gtk_css_provider_load_from_data(style, css, -1, nullptr);
}

FlValue* to_value(const WindowState* state) {
  const gboolean is_known = has_position();
  FlValue* map = fl_value_new_map();
  fl_value_set_string_take(
      map, "left",
      is_known ? fl_value_new_int(state->normal.x) : fl_value_new_null());
  fl_value_set_string_take(
      map, "top",
      is_known ? fl_value_new_int(state->normal.y) : fl_value_new_null());
  fl_value_set_string_take(map, "width",
                           fl_value_new_float(state->normal.width));
  fl_value_set_string_take(map, "height",
                           fl_value_new_float(state->normal.height));
  fl_value_set_string_take(
      map, "maximized",
      fl_value_new_bool(gtk_window_is_maximized(state->window)));
  return map;
}

void call_cb(FlMethodChannel*, FlMethodCall* call, gpointer user_data) {
  auto* state = static_cast<WindowState*>(user_data);
  const gchar* name = fl_method_call_get_name(call);
  FlValue* arguments = fl_method_call_get_args(call);
  const auto get = [arguments](const char* key) {
    return fl_value_lookup_string(arguments, key);
  };
  g_autoptr(FlValue) result = nullptr;

  if (g_strcmp0(name, "placement") == 0) {
    result = to_value(state);
  } else if (g_strcmp0(name, "place") == 0) {
    const gboolean is_known =
        fl_value_get_type(get("left")) == FL_VALUE_TYPE_INT &&
        fl_value_get_type(get("top")) == FL_VALUE_TYPE_INT;
    GdkPoint position = {};
    if (is_known) {
      position.x = fl_value_get_int(get("left"));
      position.y = fl_value_get_int(get("top"));
    }
    place(state, fl_value_get_float(get("width")),
          fl_value_get_float(get("height")), is_known ? &position : nullptr);
    if (fl_value_get_bool(get("maximized"))) {
      gtk_window_maximize(state->window);
    }
  } else if (g_strcmp0(name, "titleBar") == 0) {
    paint_title_bar(state->style, fl_value_get_int(get("background")),
                    fl_value_get_int(get("text")));
  } else if (g_strcmp0(name, "lessMotion") == 0) {
    // Flutter reports this setting itself under Linux.
    result = fl_value_new_bool(FALSE);
  } else {
    fl_method_call_respond_not_implemented(call, nullptr);
    return;
  }
  fl_method_call_respond_success(call, result, nullptr);
}

}  // namespace

void window_channel_connect(GtkWindow* window, FlView* view) {
  auto* state = g_new0(WindowState, 1);
  state->window = window;
  state->normal = {0, 0, kFirstWidth, kFirstHeight};

  gtk_widget_set_size_request(GTK_WIDGET(view), kMinimumWidth, kMinimumHeight);
  place(state, kFirstWidth, kFirstHeight, nullptr);
  g_signal_connect(window, "configure-event", G_CALLBACK(configure_cb), state);
  g_signal_connect(window, "map-event", G_CALLBACK(map_cb), state);

  state->style = gtk_css_provider_new();
  gtk_style_context_add_provider_for_screen(
      gtk_window_get_screen(window), GTK_STYLE_PROVIDER(state->style),
      GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  FlMethodChannel* channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "movietracker/window", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, call_cb, state, nullptr);
}
