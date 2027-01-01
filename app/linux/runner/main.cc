#include "data_dir.h"
#include "my_application.h"

int main(int argc, char** argv) {
  g_autofree gchar* data_dir = prepare_data_dir(argc, argv);
  const gchar* self_test = nullptr;
  for (int i = 1; i < argc && self_test == nullptr; i++) {
    if (g_str_has_prefix(argv[i], "--self-test")) self_test = argv[i];
  }
  g_autoptr(MyApplication) app = my_application_new(data_dir, self_test);
  return g_application_run(G_APPLICATION(app), argc, argv);
}
