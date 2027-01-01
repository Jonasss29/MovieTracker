#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>
#include <string>
#include <vector>

#include "data_dir.h"
#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  const std::string data_dir = PrepareDataDir();

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> dart_args = {data_dir};
  const std::vector<std::string> args = GetCommandLineArguments();
  const auto self_test =
      std::find_if(args.begin(), args.end(), [](const std::string& arg) {
        return arg.rfind("--self-test", 0) == 0;
      });
  if (self_test != args.end()) {
    dart_args.push_back(*self_test);
  }
  project.set_dart_entrypoint_arguments(dart_args);

  FlutterWindow window(project);
  // FlutterWindow decides on the size.
  if (!window.Create(L"MovieTracker", {0, 0}, {0, 0})) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
