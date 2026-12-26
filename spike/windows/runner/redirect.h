#ifndef RUNNER_REDIRECT_H_
#define RUNNER_REDIRECT_H_

// Points temp and cache variables at <exe>/../data/runtime.
// --redirect=none leaves everything alone (baseline for measurements),
// --redirect=temp sets TEMP/TMP only, the default also sets LOCALAPPDATA.
void RedirectPaths(const wchar_t* command_line);

#endif  // RUNNER_REDIRECT_H_
