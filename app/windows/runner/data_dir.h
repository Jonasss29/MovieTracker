#ifndef RUNNER_DATA_DIR_H_
#define RUNNER_DATA_DIR_H_

#include <string>

// Finds the data folder and sends temporary files there. Has to run before the
// Flutter engine starts.
//
// Returns the folder in UTF-8 for the Dart side, which never looks for it
// itself. Empty if --data-dir is not followed by a full path.
std::string PrepareDataDir();

#endif  // RUNNER_DATA_DIR_H_
