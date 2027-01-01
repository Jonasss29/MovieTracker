#include "data_dir.h"

#include <string.h>
#include <unistd.h>

#include <initializer_list>

static const char kOption[] = "--data-dir";

// Lives as long as the app, so it is never released.
static gchar** environment = nullptr;

// data/ next to the folder of the app.
static gchar* default_data_dir() {
  g_autofree gchar* exe = g_file_read_link("/proc/self/exe", nullptr);
  if (exe == nullptr) return g_strdup("");
  g_autofree gchar* app_dir = g_path_get_dirname(exe);
  g_autofree gchar* root = g_path_get_dirname(app_dir);
  return g_build_filename(root, "data", nullptr);
}

// Falls back to an empty path instead of the default, so that a typo in a test
// never touches real data.
static gchar* find_data_dir(int argc, char** argv, const gchar* default_dir) {
  const gchar* path = default_dir;
  for (int i = 1; i < argc; i++) {
    if (!g_str_has_prefix(argv[i], kOption)) continue;
    path = strcmp(argv[i], kOption) == 0 && i + 1 < argc ? argv[i + 1] : "";
    break;
  }
  // Dart cannot open paths in other encodings.
  if (!g_path_is_absolute(path) || !g_utf8_validate(path, -1, nullptr)) {
    return g_strdup("");
  }
  return g_canonicalize_filename(path, nullptr);
}

gchar** original_environment() { return environment; }

gchar* prepare_data_dir(int argc, char** argv) {
  environment = g_get_environ();
  g_autofree gchar* default_dir = default_data_dir();
  gchar* data_dir = find_data_dir(argc, argv, default_dir);
  const gboolean valid = *data_dir != '\0';

  // DataFolder in packages/core clears the folders of other processes.
  g_autofree gchar* process = g_strdup_printf("%d", getpid());
  g_autofree gchar* runtime = g_build_filename(valid ? data_dir : default_dir,
                                               "runtime", process, nullptr);
  if (valid) g_mkdir_with_parents(runtime, 0700);

  // Set even if the folder is missing: a failed write is better than a trace
  // in the folders of the user. XDG_RUNTIME_DIR has to stay, it leads to the
  // display server.
  for (const gchar* name : {"TMPDIR", "XDG_CACHE_HOME", "XDG_CONFIG_HOME",
                            "XDG_DATA_HOME", "XDG_STATE_HOME"}) {
    g_setenv(name, runtime, TRUE);
  }
  // OpenSSL in SQLCipher reads its settings and modules from fixed folders of
  // the computer otherwise. They could make the database unusable or load other
  // code. It accepts that there is nothing at this path.
  g_autofree gchar* nothing = g_build_filename(runtime, "no-openssl", nullptr);
  g_setenv("OPENSSL_CONF", nothing, TRUE);
  g_setenv("OPENSSL_MODULES", nothing, TRUE);
  g_setenv("GSETTINGS_BACKEND", "memory", TRUE);
  g_setenv("MESA_SHADER_CACHE_DISABLE", "true", TRUE);
  g_setenv("__GL_SHADER_DISK_CACHE", "0", TRUE);
  return data_dir;
}
