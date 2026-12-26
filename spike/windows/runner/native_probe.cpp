#include "native_probe.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <intrin.h>
#include <werapi.h>
#include <wtsapi32.h>

#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <memory>
#include <string>

namespace {

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;

std::unique_ptr<flutter::MethodChannel<EncodableValue>> g_channel;

LONG WINAPI ExitInsteadOfReport(EXCEPTION_POINTERS*) {
  ::TerminateProcess(::GetCurrentProcess(), 0xDEAD);
  return EXCEPTION_EXECUTE_HANDLER;
}

bool SetData(UINT format, const void* data, size_t size) {
  HGLOBAL memory = ::GlobalAlloc(GMEM_MOVEABLE, size);
  if (!memory) return false;
  memcpy(::GlobalLock(memory), data, size);
  ::GlobalUnlock(memory);
  if (::SetClipboardData(format, memory)) return true;
  ::GlobalFree(memory);
  return false;
}

// Returns the clipboard sequence number, 0 on failure.
DWORD CopyText(HWND window, const std::string& utf8, bool secret) {
  std::wstring text(utf8.size() + 1, L'\0');
  text.resize(::MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), -1, text.data(),
                                    static_cast<int>(text.size())));
  if (!::OpenClipboard(window)) return 0;
  ::EmptyClipboard();
  bool ok = true;
  if (secret) {
    // Set before the text, so no monitor sees the text without the flags.
    const DWORD no = 0;
    ok &= SetData(::RegisterClipboardFormatW(
                      L"ExcludeClipboardContentFromMonitorProcessing"),
                  &no, sizeof(no));
    ok &= SetData(::RegisterClipboardFormatW(L"CanIncludeInClipboardHistory"),
                  &no, sizeof(no));
    ok &= SetData(::RegisterClipboardFormatW(L"CanUploadToCloudClipboard"),
                  &no, sizeof(no));
  }
  ok &= SetData(CF_UNICODETEXT, text.data(), text.size() * sizeof(wchar_t));
  ::CloseClipboard();
  return ok ? ::GetClipboardSequenceNumber() : 0;
}

bool ClearClipboardIfUnchanged(HWND window, DWORD sequence) {
  if (::GetClipboardSequenceNumber() != sequence) return false;
  if (!::OpenClipboard(window)) return false;
  ::EmptyClipboard();
  ::CloseClipboard();
  return true;
}

#pragma warning(push)
#pragma warning(disable : 4702)  // Unreachable code after a deliberate crash.
void Crash(const std::string& kind) {
  if (kind == "abort") std::abort();
  if (kind == "failfast") __fastfail(FAST_FAIL_FATAL_APP_EXIT);
  volatile int* null_pointer = nullptr;
  *null_pointer = 1;
}
#pragma warning(pop)

int GetInt(const EncodableMap& args, const char* key) {
  return std::get<int>(args.at(EncodableValue(key)));
}

}  // namespace

void InstallCrashGuard(const wchar_t* command_line) {
  if (std::wstring(command_line).find(L"--crash-guard=off") !=
      std::wstring::npos) {
    return;
  }
  ::SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX);
  ::SetUnhandledExceptionFilter(ExitInsteadOfReport);
  _set_abort_behavior(0, _WRITE_ABORT_MSG | _CALL_REPORTFAULT);
  // If a report is written after all, at least keep the heap out of it.
  ::WerSetFlags(WER_FAULT_REPORTING_FLAG_NOHEAP);
}

void RaiseLockQuota(const wchar_t* command_line) {
  if (std::wstring(command_line).find(L"--working-set=default") !=
      std::wstring::npos) {
    return;
  }
  constexpr SIZE_T kMiB = 1024 * 1024;
  ::SetProcessWorkingSetSizeEx(
      ::GetCurrentProcess(), 32 * kMiB, 512 * kMiB,
      QUOTA_LIMITS_HARDWS_MIN_DISABLE | QUOTA_LIMITS_HARDWS_MAX_DISABLE);
}

void RegisterNativeProbe(HWND window, flutter::BinaryMessenger* messenger) {
  ::WTSRegisterSessionNotification(window, NOTIFY_FOR_THIS_SESSION);
  ::RegisterPowerSettingNotification(window, &GUID_CONSOLE_DISPLAY_STATE,
                                     DEVICE_NOTIFY_WINDOW_HANDLE);
  g_channel = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      messenger, "spike/native", &flutter::StandardMethodCodec::GetInstance());
  g_channel->SetMethodCallHandler([window](const auto& call, auto result) {
    const auto& method = call.method_name();
    const auto* args = std::get_if<EncodableMap>(call.arguments());
    const auto* text = std::get_if<std::string>(call.arguments());
    const auto* flag = std::get_if<bool>(call.arguments());
    if (method == "copy" || method == "copySecret") {
      result->Success(EncodableValue(static_cast<int64_t>(
          CopyText(window, *text, method == "copySecret"))));
    } else if (method == "clearIfUnchanged") {
      result->Success(EncodableValue(ClearClipboardIfUnchanged(
          window, static_cast<DWORD>(call.arguments()->LongValue()))));
    } else if (method == "captureProtection") {
      const BOOL ok = ::SetWindowDisplayAffinity(
          window, *flag ? WDA_EXCLUDEFROMCAPTURE : WDA_NONE);
      result->Success(EncodableValue(ok != FALSE));
    } else if (method == "setPlacement") {
      WINDOWPLACEMENT placement = {sizeof(placement)};
      placement.showCmd = GetInt(*args, "maximized") ? SW_SHOWMAXIMIZED
                                                     : SW_SHOWNORMAL;
      placement.rcNormalPosition = {GetInt(*args, "left"), GetInt(*args, "top"),
                                    GetInt(*args, "right"),
                                    GetInt(*args, "bottom")};
      result->Success(
          EncodableValue(::SetWindowPlacement(window, &placement) != FALSE));
    } else if (method == "getPlacement") {
      WINDOWPLACEMENT placement = {sizeof(placement)};
      ::GetWindowPlacement(window, &placement);
      const RECT& r = placement.rcNormalPosition;
      result->Success(EncodableValue(EncodableMap{
          {EncodableValue("left"), EncodableValue(static_cast<int>(r.left))},
          {EncodableValue("top"), EncodableValue(static_cast<int>(r.top))},
          {EncodableValue("right"), EncodableValue(static_cast<int>(r.right))},
          {EncodableValue("bottom"),
           EncodableValue(static_cast<int>(r.bottom))},
          {EncodableValue("maximized"),
           EncodableValue(placement.showCmd == SW_SHOWMAXIMIZED ? 1 : 0)}}));
    } else if (method == "crash") {
      Crash(*text);
    } else {
      result->NotImplemented();
    }
  });
}

void LogSessionMessage(UINT message, WPARAM wparam, LPARAM lparam) {
  std::string name;
  if (message == WM_WTSSESSION_CHANGE) {
    name = wparam == WTS_SESSION_LOCK     ? "WTS_SESSION_LOCK"
           : wparam == WTS_SESSION_UNLOCK ? "WTS_SESSION_UNLOCK"
                                          : "WTS " + std::to_string(wparam);
  } else if (message == WM_POWERBROADCAST) {
    if (wparam == PBT_APMSUSPEND) name = "PBT_APMSUSPEND";
    else if (wparam == PBT_APMRESUMEAUTOMATIC) name = "PBT_APMRESUMEAUTOMATIC";
    else if (wparam == PBT_APMRESUMESUSPEND) name = "PBT_APMRESUMESUSPEND";
    else if (wparam == PBT_POWERSETTINGCHANGE) {
      const auto* setting = reinterpret_cast<POWERBROADCAST_SETTING*>(lparam);
      name = "display state " + std::to_string(setting->Data[0]);
    } else name = "PBT " + std::to_string(wparam);
  } else {
    return;
  }
  wchar_t exe[MAX_PATH];
  ::GetModuleFileNameW(nullptr, exe, MAX_PATH);
  std::ofstream log(std::filesystem::path(exe).parent_path().parent_path() /
                        L"data" / L"events.txt",
                    std::ios::app);
  SYSTEMTIME now;
  ::GetLocalTime(&now);
  char time[16];
  sprintf_s(time, "%02d:%02d:%02d.%03d", now.wHour, now.wMinute, now.wSecond,
            now.wMilliseconds);
  log << time << " " << name << std::endl;
}
