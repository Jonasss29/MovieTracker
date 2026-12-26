#include "redirect.h"

#include <glib.h>
#include <string.h>

void redirect_paths(int argc, char** argv) {
  gboolean home = FALSE;
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "--redirect=none") == 0) return;
    if (strcmp(argv[i], "--redirect=home") == 0) home = TRUE;
  }
  g_autofree gchar* exe = g_file_read_link("/proc/self/exe", nullptr);
  if (exe == nullptr) return;
  g_autofree gchar* app_dir = g_path_get_dirname(exe);
  g_autofree gchar* root = g_path_get_dirname(app_dir);
  g_autofree gchar* runtime = g_build_filename(root, "data", "runtime", nullptr);
  if (g_mkdir_with_parents(runtime, 0700) != 0) return;

  const gchar* dirs[] = {"XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME",
                         "XDG_STATE_HOME", "TMPDIR",
                         "MESA_SHADER_CACHE_DIR", "__GL_SHADER_DISK_CACHE_PATH"};
  for (const gchar* name : dirs) g_setenv(name, runtime, TRUE);
  if (home) g_setenv("HOME", runtime, TRUE);
  g_setenv("GSETTINGS_BACKEND", "memory", TRUE);
  g_setenv("MESA_SHADER_CACHE_DISABLE", "true", TRUE);
  g_setenv("__GL_SHADER_DISK_CACHE", "0", TRUE);
}
