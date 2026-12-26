#ifndef RUNNER_NATIVE_PROBE_H_
#define RUNNER_NATIVE_PROBE_H_

#include <flutter/binary_messenger.h>
#include <windows.h>

// Turns crashes into a plain exit so Windows Error Reporting has nothing to
// store. Skipped with --crash-guard=off.
void InstallCrashGuard(const wchar_t* command_line);

// VirtualLock is limited by the minimum working set, which is tiny by default.
// Without this most of SQLCipher's lock calls fail with error 1453.
// Skipped with --working-set=default.
void RaiseLockQuota(const wchar_t* command_line);

// Method channel "spike/native".
void RegisterNativeProbe(HWND window, flutter::BinaryMessenger* messenger);

// Logs suspend, lock and display messages to <exe>/../data/events.txt.
void LogSessionMessage(UINT message, WPARAM wparam, LPARAM lparam);

#endif  // RUNNER_NATIVE_PROBE_H_
