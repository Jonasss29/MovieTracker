#include "data_dir.h"
#include "my_application.h"

int main(int argc, char** argv) {
  g_autofree gchar* data_dir = prepare_data_dir(argc, argv);
  g_autoptr(MyApplication) app = my_application_new(data_dir);
  return g_application_run(G_APPLICATION(app), argc, argv);
}
