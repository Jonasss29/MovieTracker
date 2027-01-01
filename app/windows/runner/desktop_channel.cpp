#include "desktop_channel.h"

#include <exdisp.h>
#include <flutter/standard_method_codec.h>
#include <shldisp.h>
#include <shlobj.h>
#include <wrl/client.h>

#include <cstring>
#include <string>

namespace {

using flutter::EncodableValue;
using Microsoft::WRL::ComPtr;

std::wstring ToUtf16(const std::string& utf8) {
  const int size = static_cast<int>(utf8.size());
  std::wstring text(
      ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(), size, nullptr, 0), L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(), size, text.data(),
                        static_cast<int>(text.size()));
  return text;
}

// Other programs may have the clipboard open, usually only for a moment.
bool OpenClipboardPatiently(HWND window) {
  for (int attempt = 0; attempt < 10; attempt++) {
    if (::OpenClipboard(window)) {
      return true;
    }
    ::Sleep(20);
  }
  return false;
}

bool AddToClipboard(UINT format, const void* data, size_t size) {
  HGLOBAL memory = ::GlobalAlloc(GMEM_MOVEABLE, size);
  if (!memory) {
    return false;
  }
  std::memcpy(::GlobalLock(memory), data, size);
  ::GlobalUnlock(memory);
  if (::SetClipboardData(format, memory)) {
    return true;
  }
  ::GlobalFree(memory);
  return false;
}

// Keeps |text| out of the history of Windows and out of its cloud
// (docs/SECURITY-CONCEPT.md §4.3).
bool CopyProtected(HWND window, const std::wstring& text) {
  if (!OpenClipboardPatiently(window)) {
    return false;
  }
  bool is_copied = ::EmptyClipboard();
  // Before the text, so that it never gets there without them.
  for (const wchar_t* name :
       {L"ExcludeClipboardContentFromMonitorProcessing",
        L"CanIncludeInClipboardHistory", L"CanUploadToCloudClipboard"}) {
    const DWORD no = 0;
    is_copied = is_copied && AddToClipboard(::RegisterClipboardFormatW(name),
                                            &no, sizeof(no));
  }
  is_copied = is_copied && AddToClipboard(CF_UNICODETEXT, text.c_str(),
                                          (text.size() + 1) * sizeof(wchar_t));
  ::CloseClipboard();
  return is_copied;
}

// Asks the Explorer to open |link|. If the app did that itself, the browser
// would inherit the variables from data_dir.cpp and put its temporary files
// into the data folder.
bool OpenInBrowser(const std::wstring& link) {
  // Anything else could start a program.
  if (::_wcsnicmp(link.c_str(), L"https://", 8) != 0 &&
      ::_wcsnicmp(link.c_str(), L"http://", 7) != 0) {
    return false;
  }
  ComPtr<IShellWindows> windows;
  ComPtr<IDispatch> desktop;
  ComPtr<IServiceProvider> services;
  ComPtr<IShellBrowser> browser;
  ComPtr<IShellView> view;
  ComPtr<IDispatch> background;
  ComPtr<IShellFolderViewDual> folder;
  ComPtr<IDispatch> application;
  ComPtr<IShellDispatch2> shell;
  VARIANT none = {};
  VARIANT location = {};
  location.vt = VT_I4;
  location.lVal = CSIDL_DESKTOP;
  long handle = 0;
  if (FAILED(::CoCreateInstance(CLSID_ShellWindows, nullptr,
                                CLSCTX_LOCAL_SERVER, IID_PPV_ARGS(&windows))) ||
      // S_FALSE means that there is no desktop.
      windows->FindWindowSW(&location, &none, SWC_DESKTOP, &handle,
                            SWFO_NEEDDISPATCH, &desktop) != S_OK ||
      FAILED(desktop.As(&services)) ||
      FAILED(services->QueryService(SID_STopLevelBrowser,
                                    IID_PPV_ARGS(&browser))) ||
      FAILED(browser->QueryActiveShellView(&view)) ||
      FAILED(view->GetItemObject(SVGIO_BACKGROUND,
                                 IID_PPV_ARGS(&background))) ||
      FAILED(background.As(&folder)) ||
      FAILED(folder->get_Application(&application)) ||
      FAILED(application.As(&shell))) {
    return false;
  }
  // Otherwise the browser would stay behind the window of the app.
  ::CoAllowSetForegroundWindow(shell.Get(), nullptr);
  BSTR file = ::SysAllocString(link.c_str());
  const HRESULT result = shell->ShellExecute(file, none, none, none, none);
  ::SysFreeString(file);
  return SUCCEEDED(result);
}

}  // namespace

DesktopChannel::DesktopChannel(HWND window, flutter::BinaryMessenger* messenger)
    : channel_(messenger, "movietracker/desktop",
               &flutter::StandardMethodCodec::GetInstance()) {
  channel_.SetMethodCallHandler([window](const auto& call, auto result) {
    const auto* text = std::get_if<std::string>(call.arguments());
    if (call.method_name() == "copy" && text) {
      result->Success(EncodableValue(CopyProtected(window, ToUtf16(*text))));
    } else if (call.method_name() == "openLink" && text) {
      result->Success(EncodableValue(OpenInBrowser(ToUtf16(*text))));
    } else {
      result->NotImplemented();
    }
  });
}
