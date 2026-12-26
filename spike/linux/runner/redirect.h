#ifndef RUNNER_REDIRECT_H_
#define RUNNER_REDIRECT_H_

// Points cache, config and temp variables at <exe>/../data/runtime.
// --redirect=none leaves everything alone (baseline for measurements),
// --redirect=home also replaces HOME.
void redirect_paths(int argc, char** argv);

#endif  // RUNNER_REDIRECT_H_
