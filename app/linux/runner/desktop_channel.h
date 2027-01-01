#ifndef RUNNER_DESKTOP_CHANNEL_H_
#define RUNNER_DESKTOP_CHANNEL_H_

#include <flutter_linux/flutter_linux.h>

// Hands texts to other programs: to the clipboard and to the browser. The other
// side is in lib/desktop/.
void desktop_channel_connect(FlView* view);

#endif  // RUNNER_DESKTOP_CHANNEL_H_
