#ifndef RUNNER_NATIVE_PROBE_H_
#define RUNNER_NATIVE_PROBE_H_

#include <flutter_linux/flutter_linux.h>

// Method channel "spike/native" plus logging of logind signals.
void register_native_probe(GtkWindow* window, FlView* view);

#endif  // RUNNER_NATIVE_PROBE_H_
