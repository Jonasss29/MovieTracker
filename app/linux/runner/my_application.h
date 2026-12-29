#ifndef FLUTTER_MY_APPLICATION_H_
#define FLUTTER_MY_APPLICATION_H_

#include <gtk/gtk.h>

G_DECLARE_FINAL_TYPE(MyApplication,
                     my_application,
                     MY,
                     APPLICATION,
                     GtkApplication)

/**
 * my_application_new:
 * @data_dir: the data folder, handed to the Dart side.
 * @self_test: whether the Dart side also gets the option --self-test.
 *
 * Creates a new Flutter-based application.
 *
 * Returns: a new #MyApplication.
 */
MyApplication* my_application_new(const gchar* data_dir, gboolean self_test);

#endif  // FLUTTER_MY_APPLICATION_H_
