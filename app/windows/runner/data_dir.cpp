#include "data_dir.h"

#include <windows.h>

#include <filesystem>
#include <string>
#include <system_error>
#include <vector>

#include "utils.h"

namespace {

namespace fs = std::filesystem;

// data/ next to the folder of the app.
fs::path DefaultDataDir() {
  // The longest path Windows supports.
  std::wstring exe(32768, L'\0');
  exe.resize(::GetModuleFileNameW(nullptr, exe.data(),
                                  static_cast<DWORD>(exe.size())));
  return fs::path(exe).parent_path().parent_path() / L"data";
}

// Falls back to an empty path instead of the default, so that a typo in a test
// never touches real data.
fs::path FindDataDir(const fs::path& default_dir) {
  const std::string option = "--data-dir";
  const std::vector<std::string> args = GetCommandLineArguments();
  for (size_t i = 0; i < args.size(); i++) {
    if (args[i].compare(0, option.size(), option) != 0) {
      continue;
    }
    if (args[i] != option || i + 1 == args.size()) {
      return fs::path();
    }
    const fs::path path = fs::u8path(args[i + 1]).lexically_normal();
    return path.is_absolute() ? path : fs::path();
  }
  return default_dir;
}

}  // namespace

std::string PrepareDataDir() {
  const fs::path default_dir = DefaultDataDir();
  const fs::path data_dir = FindDataDir(default_dir);

  // DataFolder in packages/core clears the folders of other processes.
  const fs::path runtime = (data_dir.empty() ? default_dir : data_dir) /
                           L"runtime" /
                           std::to_wstring(::GetCurrentProcessId());
  if (!data_dir.empty()) {
    std::error_code ignored;
    fs::create_directories(runtime, ignored);
  }

  // Set even if the folder is missing: a failed write is better than a trace
  // in the folders of the user. SetEnvironmentVariable covers Win32, _wputenv_s
  // the copy of the C runtime.
  for (const wchar_t* name : {L"TEMP", L"TMP"}) {
    ::SetEnvironmentVariableW(name, runtime.c_str());
    ::_wputenv_s(name, runtime.c_str());
  }
  return Utf8FromUtf16(data_dir.c_str());
}
