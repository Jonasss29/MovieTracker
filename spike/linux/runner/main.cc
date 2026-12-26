#include "my_application.h"

#include "redirect.h"

int main(int argc, char** argv) {
  redirect_paths(argc, argv);
  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
