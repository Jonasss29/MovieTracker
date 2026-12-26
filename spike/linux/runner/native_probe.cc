#include "native_probe.h"

#include <stdio.h>
#include <string.h>

static gchar* g_secret = nullptr;

static void log_event(const gchar* text) {
  g_autofree gchar* exe = g_file_read_link("/proc/self/exe", nullptr);
  g_autofree gchar* app_dir = g_path_get_dirname(exe);
  g_autofree gchar* root = g_path_get_dirname(app_dir);
  g_autofree gchar* path = g_build_filename(root, "data", "events.txt", nullptr);
  g_autoptr(GDateTime) now = g_date_time_new_now_local();
  g_autofree gchar* time = g_date_time_format(now, "%H:%M:%S");
  FILE* file = fopen(path, "a");
  if (file == nullptr) return;
  fprintf(file, "%s %s\n", time, text);
  fclose(file);
}

static void logind_signal_cb(GDBusConnection*, const gchar*, const gchar* path,
                             const gchar*, const gchar* signal, GVariant* args,
                             gpointer) {
  g_autofree gchar* printed = g_variant_print(args, FALSE);
  g_autofree gchar* line = g_strdup_printf("%s %s %s", signal, printed, path);
  log_event(line);
}

static void clipboard_get_cb(GtkClipboard*, GtkSelectionData* data, guint info,
                             gpointer) {
  if (info == 1) {
    // Klipper and other managers skip entries carrying this hint.
    gtk_selection_data_set(data, gtk_selection_data_get_target(data), 8,
                           reinterpret_cast<const guchar*>("secret"), 6);
  } else {
    gtk_selection_data_set_text(data, g_secret, -1);
  }
}

static void clipboard_clear_cb(GtkClipboard*, gpointer) {
  g_clear_pointer(&g_secret, g_free);
}

static FlValue* handle(const gchar* method, FlValue* args, GtkWindow* window) {
  GtkClipboard* clipboard = gtk_clipboard_get(GDK_SELECTION_CLIPBOARD);
  if (strcmp(method, "copySecret") == 0) {
    gchar* text = g_strdup(fl_value_get_string(args));
    GtkTargetEntry targets[] = {
        {const_cast<gchar*>("x-kde-passwordManagerHint"), 0, 1},
        {const_cast<gchar*>("UTF8_STRING"), 0, 0},
        {const_cast<gchar*>("text/plain;charset=utf-8"), 0, 0},
    };
    const gboolean ok = gtk_clipboard_set_with_data(
        clipboard, targets, G_N_ELEMENTS(targets), clipboard_get_cb,
        clipboard_clear_cb, nullptr);
    g_secret = text;  // After the call: it clears the previous owner's data.
    return fl_value_new_int(ok ? 1 : 0);
  }
  if (strcmp(method, "clearIfUnchanged") == 0) {
    const gboolean own = g_secret != nullptr;
    // gtk_clipboard_clear only gives up ownership; a clipboard manager may then
    // bring the old text back. Overwriting replaces it there as well.
    if (own) gtk_clipboard_set_text(clipboard, " ", 1);
    return fl_value_new_bool(own);
  }
  if (strcmp(method, "clipboardTargets") == 0) {
    GdkAtom* atoms = nullptr;
    gint count = 0;
    g_autoptr(FlValue) list = fl_value_new_list();
    if (gtk_clipboard_wait_for_targets(clipboard, &atoms, &count)) {
      for (gint i = 0; i < count; i++) {
        g_autofree gchar* name = gdk_atom_name(atoms[i]);
        fl_value_append_take(list, fl_value_new_string(name));
      }
      g_free(atoms);
    }
    return fl_value_ref(list);
  }
  if (strcmp(method, "getPlacement") == 0) {
    gint x, y, w, h;
    gtk_window_get_position(window, &x, &y);
    gtk_window_get_size(window, &w, &h);
    g_autofree gchar* text = g_strdup_printf(
        "%d,%d %dx%d on %s", x, y, w, h,
        G_OBJECT_TYPE_NAME(gdk_display_get_default()));
    return fl_value_new_string(text);
  }
  if (strcmp(method, "setPlacement") == 0) {
    auto get = [&](const gchar* key) {
      return static_cast<gint>(
          fl_value_get_int(fl_value_lookup_string(args, key)));
    };
    gtk_window_move(window, get("left"), get("top"));
    gtk_window_resize(window, get("right") - get("left"),
                      get("bottom") - get("top"));
    return fl_value_new_bool(TRUE);
  }
  return nullptr;
}

static void method_call_cb(FlMethodChannel*, FlMethodCall* call,
                           gpointer window) {
  g_autoptr(FlValue) value =
      handle(fl_method_call_get_name(call), fl_method_call_get_args(call),
             GTK_WINDOW(window));
  if (value == nullptr) {
    fl_method_call_respond_not_implemented(call, nullptr);
  } else {
    fl_method_call_respond_success(call, value, nullptr);
  }
}

void register_native_probe(GtkWindow* window, FlView* view) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  static FlMethodChannel* channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)), "spike/native",
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, method_call_cb, window,
                                            nullptr);

  static GDBusConnection* bus =
      g_bus_get_sync(G_BUS_TYPE_SYSTEM, nullptr, nullptr);
  if (bus == nullptr) return;
  const gchar* signals[] = {"PrepareForSleep", "Lock", "Unlock"};
  for (const gchar* signal : signals) {
    g_dbus_connection_signal_subscribe(
        bus, "org.freedesktop.login1", nullptr, signal, nullptr, nullptr,
        G_DBUS_SIGNAL_FLAGS_NONE, logind_signal_cb, nullptr, nullptr);
  }
}
