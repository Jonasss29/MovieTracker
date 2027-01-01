#ifndef RUNNER_DATA_DIR_H_
#define RUNNER_DATA_DIR_H_

#include <glib.h>

// Finds the data folder and sends everything there that GTK, the engine and
// the graphics driver write on their own. Has to run before anything else uses
// GLib or GTK.
//
// Returns the folder for the Dart side, which never looks for it itself. Empty
// if --data-dir is not followed by a full path. Free with g_free().
gchar* prepare_data_dir(int argc, char** argv);

// The variables from before prepare_data_dir(), for other programs that the app
// starts.
gchar** original_environment();

#endif  // RUNNER_DATA_DIR_H_
