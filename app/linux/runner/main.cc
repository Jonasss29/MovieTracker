#include "data_dir.h"
#include "my_application.h"

int main(int argc, char** argv) {
  g_autofree gchar* data_dir = prepare_data_dir(argc, argv);
  const gboolean self_test = g_strv_contains(argv, "--self-test");
  g_autoptr(MyApplication) app = my_application_new(data_dir, self_test);
  return g_application_run(G_APPLICATION(app), argc, argv);
}
