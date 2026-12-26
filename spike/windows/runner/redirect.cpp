#include "redirect.h"

#include <windows.h>

#include <filesystem>
#include <string>

void RedirectPaths(const wchar_t* command_line) {
  const std::wstring args(command_line);
  if (args.find(L"--redirect=none") != std::wstring::npos) {
    return;
  }
  std::wstring exe(32768, L'\0');
  exe.resize(::GetModuleFileNameW(nullptr, exe.data(),
                                  static_cast<DWORD>(exe.size())));
  const std::filesystem::path runtime =
      std::filesystem::path(exe).parent_path().parent_path() / L"data" /
      L"runtime";
  std::error_code error;
  std::filesystem::create_directories(runtime, error);
  if (error) {
    return;
  }
  // SetEnvironmentVariable covers Win32, _wputenv_s the CRT copy.
  auto set = [&](const wchar_t* name) {
    ::SetEnvironmentVariableW(name, runtime.c_str());
    ::_wputenv_s(name, runtime.c_str());
  };
  set(L"TEMP");
  set(L"TMP");
  if (args.find(L"--redirect=temp") == std::wstring::npos) {
    set(L"LOCALAPPDATA");
  }
}
