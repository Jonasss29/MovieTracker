#include "desktop_channel.h"

#include <gtk/gtk.h>
#include <sys/wait.h>

#include "data_dir.h"

namespace {

// What other programs can ask the clipboard for.
enum Content : guint { kText, kHint };

constexpr char kSecret[] = "secret";

// So long it may take until it is clear that the browser does not open.
constexpr guint kBrowserSeconds = 10;

void get_content_cb(GtkClipboard*, GtkSelectionData* data, guint content,
                    gpointer text) {
  if (content == kHint) {
    gtk_selection_data_set(data, gtk_selection_data_get_target(data), 8,
                           reinterpret_cast<const guchar*>(kSecret),
                           sizeof(kSecret) - 1);
  } else {
    gtk_selection_data_set_text(data, static_cast<const gchar*>(text), -1);
  }
}

void forget_content_cb(GtkClipboard*, gpointer text) { g_free(text); }

// Asks clipboard managers not to keep |text| (docs/SECURITY-CONCEPT.md §4.3).
gboolean copy_protected(const gchar* text) {
  GtkTargetList* list = gtk_target_list_new(nullptr, 0);
  gtk_target_list_add(
      list, gdk_atom_intern_static_string("x-kde-passwordManagerHint"), 0,
      kHint);
  gtk_target_list_add_text_targets(list, kText);
  gint count = 0;
  GtkTargetEntry* targets = gtk_target_table_new_from_list(list, &count);

  gchar* copy = g_strdup(text);
  const gboolean is_copied = gtk_clipboard_set_with_data(
      gtk_clipboard_get(GDK_SELECTION_CLIPBOARD), targets, count,
      get_content_cb, forget_content_cb, copy);
  if (!is_copied) g_free(copy);

  gtk_target_table_free(targets, count);
  gtk_target_list_unref(list);
  return is_copied;
}

void respond(FlMethodCall* call, gboolean has_worked) {
  g_autoptr(FlValue) result = fl_value_new_bool(has_worked);
  fl_method_call_respond_success(call, result, nullptr);
}

// Lives until xdg-open has ended.
struct Opening {
  // Null as soon as it has been answered.
  FlMethodCall* call;
  guint timer;
};

void answer(Opening* opening, gboolean has_worked) {
  respond(opening->call, has_worked);
  g_clear_object(&opening->call);
}

// Some browsers keep xdg-open busy until the user closes them.
gboolean still_open_cb(gpointer user_data) {
  answer(static_cast<Opening*>(user_data), TRUE);
  return G_SOURCE_REMOVE;
}

void ended_cb(GPid process, gint status, gpointer user_data) {
  auto* opening = static_cast<Opening*>(user_data);
  g_spawn_close_pid(process);
  if (opening->call != nullptr) {
    g_source_remove(opening->timer);
    answer(opening, WIFEXITED(status) && WEXITSTATUS(status) == 0);
  }
  g_free(opening);
}

// Starts the browser as if the user had done it. With the variables from
// data_dir.cc, it would use an empty profile in the data folder, and nobody
// could tell which browser the user prefers.
void open_in_browser(FlMethodCall* call, const gchar* link) {
  // Anything else could start a program.
  if (g_ascii_strncasecmp(link, "https://", 8) != 0 &&
      g_ascii_strncasecmp(link, "http://", 7) != 0) {
    respond(call, FALSE);
    return;
  }
  const gchar* command[] = {"xdg-open", link, nullptr};
  GPid process;
  // Browsers write a lot to the console, maybe even the link.
  const auto flags = static_cast<GSpawnFlags>(
      G_SPAWN_SEARCH_PATH | G_SPAWN_DO_NOT_REAP_CHILD |
      G_SPAWN_STDOUT_TO_DEV_NULL | G_SPAWN_STDERR_TO_DEV_NULL);
  if (!g_spawn_async(nullptr, const_cast<gchar**>(command),
                     original_environment(), flags, nullptr, nullptr, &process,
                     nullptr)) {
    respond(call, FALSE);
    return;
  }
  auto* opening = g_new0(Opening, 1);
  opening->call = FL_METHOD_CALL(g_object_ref(call));
  opening->timer = g_timeout_add_seconds(kBrowserSeconds, still_open_cb,
                                         opening);
  g_child_watch_add(process, ended_cb, opening);
}

void call_cb(FlMethodChannel*, FlMethodCall* call, gpointer) {
  const gchar* name = fl_method_call_get_name(call);
  FlValue* text = fl_method_call_get_args(call);
  const gboolean is_text = fl_value_get_type(text) == FL_VALUE_TYPE_STRING;
  if (g_strcmp0(name, "copy") == 0 && is_text) {
    respond(call, copy_protected(fl_value_get_string(text)));
  } else if (g_strcmp0(name, "openLink") == 0 && is_text) {
    open_in_browser(call, fl_value_get_string(text));
  } else {
    fl_method_call_respond_not_implemented(call, nullptr);
  }
}

}  // namespace

void desktop_channel_connect(FlView* view) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  // Lives as long as the app, so it is never released.
  FlMethodChannel* channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "movietracker/desktop", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, call_cb, nullptr, nullptr);
}
