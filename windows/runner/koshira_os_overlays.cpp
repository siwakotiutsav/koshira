#include "koshira_os_overlays.h"

#include <windowsx.h>

#include <algorithm>
#include <vector>

namespace {
constexpr wchar_t kFloatingClassName[] = L"KoshiraFloatingTimerOverlayWnd";
constexpr wchar_t kDetoxClassName[] = L"KoshiraDetoxBlockOverlayWnd";
constexpr wchar_t kQuickAddClassName[] = L"KoshiraQuickAddPopupWnd";
constexpr UINT_PTR kDetoxTimerId = 4501;
constexpr int kQuickAddHotkeyId = 5101;
constexpr int kQuickAddEditId = 5102;
constexpr int kQuickAddAddBtnId = 5103;
constexpr int kQuickAddVoiceBtnId = 5104;
constexpr int kFloatingWidth = 228;
constexpr int kFloatingHeight = 68;
constexpr int kQuickAddWidth = 540;
constexpr int kQuickAddHeight = 114;
}  // namespace

KoshiraOsOverlays::KoshiraOsOverlays(HWND main_hwnd) : main_hwnd_(main_hwnd) {}

KoshiraOsOverlays::~KoshiraOsOverlays() {
  if (hotkey_registered_ && main_hwnd_ != nullptr) {
    UnregisterHotKey(main_hwnd_, kQuickAddHotkeyId);
    hotkey_registered_ = false;
  }
  HideQuickAddPopup();
  HideFloatingTimer();
  HideDetoxOverlay();
}

std::wstring KoshiraOsOverlays::Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return std::wstring();
  int len = MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(),
                                static_cast<int>(utf8.size()), nullptr, 0);
  if (len <= 0) return std::wstring();
  std::wstring out(static_cast<size_t>(len), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), static_cast<int>(utf8.size()),
                      out.data(), len);
  return out;
}

std::string KoshiraOsOverlays::WideToUtf8(const std::wstring& wide) {
  if (wide.empty()) return std::string();
  int len = WideCharToMultiByte(CP_UTF8, 0, wide.c_str(),
                                static_cast<int>(wide.size()), nullptr, 0,
                                nullptr, nullptr);
  if (len <= 0) return std::string();
  std::string out(static_cast<size_t>(len), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide.c_str(), static_cast<int>(wide.size()),
                      out.data(), len, nullptr, nullptr);
  return out;
}

void KoshiraOsOverlays::RegisterChannel(flutter::BinaryMessenger* messenger) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "com.koshira.app/os_overlay",
      &flutter::StandardMethodCodec::GetInstance());

  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        HandleMethodCall(call, std::move(result));
      });

  // Register global Ctrl+Shift+K hotkey for zero-app-open Quick-Add capture
  if (main_hwnd_ != nullptr && !hotkey_registered_) {
    hotkey_registered_ =
        RegisterHotKey(main_hwnd_, kQuickAddHotkeyId,
                       MOD_CONTROL | MOD_SHIFT | MOD_NOREPEAT, 'K') != FALSE;
  }
}

void KoshiraOsOverlays::HandleHotKey(int hotkey_id) {
  if (hotkey_id == kQuickAddHotkeyId) {
    if (quick_add_hwnd_ != nullptr) {
      HideQuickAddPopup();
    } else {
      ShowQuickAddPopup();
    }
  }
}

void KoshiraOsOverlays::NotifyWindowMinimized(bool minimized) {
  if (!channel_) return;
  channel_->InvokeMethod(
      "onWindowMinimizedChanged",
      std::make_unique<flutter::EncodableValue>(minimized));
}

void KoshiraOsOverlays::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();

  if (method == "hasOverlayPermission" || method == "hasDetoxAccessPermission") {
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "isMainWindowMinimized") {
    bool minimized = main_hwnd_ != nullptr && IsIconic(main_hwnd_) != FALSE;
    result->Success(flutter::EncodableValue(minimized));
    return;
  }

  if (method == "showFloatingTimer" || method == "updateFloatingTimer") {
    std::string time_str = "25:00";
    std::string label_str = "Research Mode";
    if (const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments())) {
      auto t_it = args->find(flutter::EncodableValue("timeText"));
      if (t_it != args->end()) {
        if (const auto* s = std::get_if<std::string>(&t_it->second)) {
          time_str = *s;
        }
      }
      auto l_it = args->find(flutter::EncodableValue("label"));
      if (l_it != args->end()) {
        if (const auto* s = std::get_if<std::string>(&l_it->second)) {
          label_str = *s;
        }
      }
    }
    ShowOrUpdateFloatingTimer(Utf8ToWide(time_str), Utf8ToWide(label_str));
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "hideFloatingTimer") {
    HideFloatingTimer();
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "getForegroundProcessInfo") {
    HWND fg = GetForegroundWindow();
    flutter::EncodableMap info;
    if (fg == nullptr || fg == main_hwnd_ || fg == floating_hwnd_ ||
        fg == detox_hwnd_) {
      info[flutter::EncodableValue("pid")] = flutter::EncodableValue(0);
      info[flutter::EncodableValue("exeName")] = flutter::EncodableValue("");
      info[flutter::EncodableValue("windowTitle")] = flutter::EncodableValue("");
      result->Success(flutter::EncodableValue(info));
      return;
    }

    DWORD pid = 0;
    GetWindowThreadProcessId(fg, &pid);

    wchar_t title_buf[512] = {0};
    GetWindowTextW(fg, title_buf, 511);

    std::wstring exe_name;
    HANDLE proc = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
    if (proc != nullptr) {
      wchar_t path_buf[MAX_PATH] = {0};
      DWORD size = MAX_PATH;
      if (QueryFullProcessImageNameW(proc, 0, path_buf, &size)) {
        std::wstring full_path(path_buf);
        size_t pos = full_path.find_last_of(L"\\/");
        exe_name = (pos != std::wstring::npos) ? full_path.substr(pos + 1)
                                               : full_path;
      }
      CloseHandle(proc);
    }

    info[flutter::EncodableValue("pid")] =
        flutter::EncodableValue(static_cast<int>(pid));
    info[flutter::EncodableValue("exeName")] =
        flutter::EncodableValue(WideToUtf8(exe_name));
    info[flutter::EncodableValue("windowTitle")] =
        flutter::EncodableValue(WideToUtf8(std::wstring(title_buf)));
    result->Success(flutter::EncodableValue(info));
    return;
  }

  if (method == "showDetoxCountdownAndKill") {
    DWORD pid = 0;
    std::string target = "Blocked App";
    std::string msg = "Stay focused. Your future self will thank you.";
    int seconds = 5;
    if (const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments())) {
      auto p_it = args->find(flutter::EncodableValue("pid"));
      if (p_it != args->end()) {
        if (const auto* v = std::get_if<int32_t>(&p_it->second)) {
          pid = static_cast<DWORD>(*v);
        }
      }
      auto t_it = args->find(flutter::EncodableValue("targetName"));
      if (t_it != args->end()) {
        if (const auto* s = std::get_if<std::string>(&t_it->second)) {
          target = *s;
        }
      }
      auto m_it = args->find(flutter::EncodableValue("message"));
      if (m_it != args->end()) {
        if (const auto* s = std::get_if<std::string>(&m_it->second)) {
          msg = *s;
        }
      }
      auto c_it = args->find(flutter::EncodableValue("countdownSeconds"));
      if (c_it != args->end()) {
        if (const auto* v = std::get_if<int32_t>(&c_it->second)) {
          seconds = std::clamp(*v, 1, 30);
        }
      }
    }
    ShowDetoxCountdownAndKill(pid, Utf8ToWide(target), Utf8ToWide(msg),
                              seconds);
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "hideDetoxOverlay") {
    HideDetoxOverlay();
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "showQuickAddPopup") {
    ShowQuickAddPopup();
    result->Success(flutter::EncodableValue(true));
    return;
  }

  result->NotImplemented();
}

void KoshiraOsOverlays::ShowOrUpdateFloatingTimer(
    const std::wstring& time_text, const std::wstring& label) {
  timer_text_ = time_text;
  timer_label_ = label;

  if (floating_hwnd_ == nullptr) {
    HINSTANCE hinst = GetModuleHandleW(nullptr);
    WNDCLASSEXW wc = {};
    wc.cbSize = sizeof(wc);
    wc.style = CS_HREDRAW | CS_VREDRAW;
    wc.lpfnWndProc = FloatingWndProc;
    wc.hInstance = hinst;
    wc.hCursor = LoadCursorW(nullptr, IDC_HAND);
    wc.lpszClassName = kFloatingClassName;
    RegisterClassExW(&wc);

    RECT work_area = {0, 0, 1280, 720};
    SystemParametersInfoW(SPI_GETWORKAREA, 0, &work_area, 0);
    int x = work_area.right - kFloatingWidth - 24;
    int y = work_area.bottom - kFloatingHeight - 24;

    floating_hwnd_ = CreateWindowExW(
        WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_LAYERED,
        kFloatingClassName,
        L"Koshira Timer",
        WS_POPUP,
        x, y, kFloatingWidth, kFloatingHeight,
        nullptr, nullptr, hinst, this);

    if (floating_hwnd_ != nullptr) {
      SetLayeredWindowAttributes(floating_hwnd_, 0, 242, LWA_ALPHA);
      HRGN rgn = CreateRoundRectRgn(0, 0, kFloatingWidth + 1,
                                    kFloatingHeight + 1, 24, 24);
      SetWindowRgn(floating_hwnd_, rgn, TRUE);
      ShowWindow(floating_hwnd_, SW_SHOWNOACTIVATE);
    }
  } else {
    ShowWindow(floating_hwnd_, SW_SHOWNOACTIVATE);
    InvalidateRect(floating_hwnd_, nullptr, TRUE);
  }
}

void KoshiraOsOverlays::HideFloatingTimer() {
  if (floating_hwnd_ != nullptr) {
    DestroyWindow(floating_hwnd_);
    floating_hwnd_ = nullptr;
  }
}

void KoshiraOsOverlays::RestoreMainWindow() {
  HideFloatingTimer();
  if (main_hwnd_ != nullptr) {
    ShowWindow(main_hwnd_, SW_RESTORE);
    SetForegroundWindow(main_hwnd_);
  }
}

void KoshiraOsOverlays::PaintFloatingTimer(HWND hwnd) {
  PAINTSTRUCT ps;
  HDC hdc = BeginPaint(hwnd, &ps);

  RECT rc;
  GetClientRect(hwnd, &rc);

  HBRUSH bg = CreateSolidBrush(RGB(59, 7, 100));
  FillRect(hdc, &rc, bg);
  DeleteObject(bg);

  HPEN border_pen = CreatePen(PS_SOLID, 2, RGB(168, 85, 247));
  HGDIOBJ old_pen = SelectObject(hdc, border_pen);
  HGDIOBJ old_brush = SelectObject(hdc, GetStockObject(NULL_BRUSH));
  RoundRect(hdc, 1, 1, rc.right - 1, rc.bottom - 1, 22, 22);
  SelectObject(hdc, old_brush);
  SelectObject(hdc, old_pen);
  DeleteObject(border_pen);

  // Glowing status dot
  HBRUSH dot = CreateSolidBrush(RGB(52, 211, 153));
  old_brush = SelectObject(hdc, dot);
  HPEN null_pen = CreatePen(PS_NULL, 0, 0);
  old_pen = SelectObject(hdc, null_pen);
  Ellipse(hdc, 16, 27, 28, 39);
  SelectObject(hdc, old_pen);
  SelectObject(hdc, old_brush);
  DeleteObject(null_pen);
  DeleteObject(dot);

  SetBkMode(hdc, TRANSPARENT);

  HFONT time_font = CreateFontW(
      26, 0, 0, 0, FW_BOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
      OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
      DEFAULT_PITCH | FF_SWISS, L"Segoe UI");
  HGDIOBJ old_font = SelectObject(hdc, time_font);
  SetTextColor(hdc, RGB(255, 255, 255));
  RECT time_rc = {38, 8, rc.right - 12, 38};
  DrawTextW(hdc, timer_text_.c_str(), -1, &time_rc,
            DT_LEFT | DT_VCENTER | DT_SINGLELINE);
  SelectObject(hdc, old_font);
  DeleteObject(time_font);

  HFONT sub_font = CreateFontW(
      14, 0, 0, 0, FW_SEMIBOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
      OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
      DEFAULT_PITCH | FF_SWISS, L"Segoe UI");
  old_font = SelectObject(hdc, sub_font);
  SetTextColor(hdc, RGB(216, 180, 254));
  RECT lbl_rc = {38, 38, rc.right - 12, 60};
  std::wstring sub = timer_label_ + L" · Click to open";
  DrawTextW(hdc, sub.c_str(), -1, &lbl_rc,
            DT_LEFT | DT_VCENTER | DT_SINGLELINE | DT_END_ELLIPSIS);
  SelectObject(hdc, old_font);
  DeleteObject(sub_font);

  EndPaint(hwnd, &ps);
}

LRESULT CALLBACK KoshiraOsOverlays::FloatingWndProc(HWND hwnd, UINT msg,
                                                    WPARAM wparam,
                                                    LPARAM lparam) {
  auto* self = reinterpret_cast<KoshiraOsOverlays*>(
      GetWindowLongPtrW(hwnd, GWLP_USERDATA));

  if (msg == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lparam);
    self = reinterpret_cast<KoshiraOsOverlays*>(cs->lpCreateParams);
    SetWindowLongPtrW(hwnd, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(self));
  }

  if (self == nullptr) {
    return DefWindowProcW(hwnd, msg, wparam, lparam);
  }

  switch (msg) {
    case WM_PAINT:
      self->PaintFloatingTimer(hwnd);
      return 0;
    case WM_LBUTTONDOWN: {
      self->dragging_ = true;
      self->moved_during_drag_ = false;
      GetCursorPos(&self->drag_start_cursor_);
      RECT rc;
      GetWindowRect(hwnd, &rc);
      self->drag_start_window_ = {rc.left, rc.top};
      SetCapture(hwnd);
      return 0;
    }
    case WM_MOUSEMOVE: {
      if (self->dragging_) {
        POINT cur;
        GetCursorPos(&cur);
        int dx = cur.x - self->drag_start_cursor_.x;
        int dy = cur.y - self->drag_start_cursor_.y;
        if (abs(dx) > 4 || abs(dy) > 4) {
          self->moved_during_drag_ = true;
        }
        SetWindowPos(hwnd, HWND_TOPMOST,
                     self->drag_start_window_.x + dx,
                     self->drag_start_window_.y + dy,
                     0, 0, SWP_NOSIZE | SWP_NOACTIVATE);
      }
      return 0;
    }
    case WM_LBUTTONUP: {
      if (self->dragging_) {
        self->dragging_ = false;
        ReleaseCapture();
        if (!self->moved_during_drag_) {
          self->RestoreMainWindow();
        }
      }
      return 0;
    }
  }
  return DefWindowProcW(hwnd, msg, wparam, lparam);
}

void KoshiraOsOverlays::ShowDetoxCountdownAndKill(
    DWORD target_pid, const std::wstring& target_name,
    const std::wstring& message, int countdown_seconds) {
  if (detox_hwnd_ != nullptr) {
    return;  // Already counting down
  }
  detox_target_pid_ = target_pid;
  detox_target_name_ = target_name;
  detox_message_ = message;
  detox_remaining_sec_ = countdown_seconds;

  HINSTANCE hinst = GetModuleHandleW(nullptr);
  WNDCLASSEXW wc = {};
  wc.cbSize = sizeof(wc);
  wc.style = CS_HREDRAW | CS_VREDRAW;
  wc.lpfnWndProc = DetoxWndProc;
  wc.hInstance = hinst;
  wc.hCursor = LoadCursorW(nullptr, IDC_ARROW);
  wc.lpszClassName = kDetoxClassName;
  RegisterClassExW(&wc);

  int screen_w = GetSystemMetrics(SM_CXSCREEN);
  int screen_h = GetSystemMetrics(SM_CYSCREEN);

  detox_hwnd_ = CreateWindowExW(
      WS_EX_TOPMOST | WS_EX_TOOLWINDOW,
      kDetoxClassName,
      L"Koshira Detox Mode",
      WS_POPUP | WS_VISIBLE,
      0, 0, screen_w, screen_h,
      nullptr, nullptr, hinst, this);

  if (detox_hwnd_ != nullptr) {
    SetForegroundWindow(detox_hwnd_);
    SetTimer(detox_hwnd_, kDetoxTimerId, 1000, nullptr);
  }
}

void KoshiraOsOverlays::HideDetoxOverlay() {
  if (detox_hwnd_ != nullptr) {
    KillTimer(detox_hwnd_, kDetoxTimerId);
    DestroyWindow(detox_hwnd_);
    detox_hwnd_ = nullptr;
  }
}

void KoshiraOsOverlays::TerminateBlockedTarget() {
  if (detox_target_pid_ != 0 &&
      detox_target_pid_ != GetCurrentProcessId()) {
    HANDLE hproc = OpenProcess(PROCESS_TERMINATE, FALSE, detox_target_pid_);
    if (hproc != nullptr) {
      TerminateProcess(hproc, 0);
      CloseHandle(hproc);
    }
  }
  detox_target_pid_ = 0;
  HideDetoxOverlay();
}

void KoshiraOsOverlays::PaintDetoxOverlay(HWND hwnd) {
  PAINTSTRUCT ps;
  HDC hdc = BeginPaint(hwnd, &ps);

  RECT rc;
  GetClientRect(hwnd, &rc);

  HBRUSH bg = CreateSolidBrush(RGB(30, 27, 75));
  FillRect(hdc, &rc, bg);
  DeleteObject(bg);

  SetBkMode(hdc, TRANSPARENT);
  int mid_y = (rc.bottom - rc.top) / 2;

  HFONT badge_font = CreateFontW(
      20, 0, 0, 0, FW_BOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
      OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
      DEFAULT_PITCH | FF_SWISS, L"Segoe UI");
  HGDIOBJ old_font = SelectObject(hdc, badge_font);
  SetTextColor(hdc, RGB(192, 132, 252));
  RECT r1 = {40, mid_y - 160, rc.right - 40, mid_y - 120};
  DrawTextW(hdc, L"KOSHIRA DETOX MODE ACTIVE", -1, &r1,
            DT_CENTER | DT_VCENTER | DT_SINGLELINE);
  SelectObject(hdc, old_font);
  DeleteObject(badge_font);

  HFONT title_font = CreateFontW(
      44, 0, 0, 0, FW_BOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
      OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
      DEFAULT_PITCH | FF_SWISS, L"Segoe UI");
  old_font = SelectObject(hdc, title_font);
  SetTextColor(hdc, RGB(255, 255, 255));
  std::wstring blocked_line = L"Blocked: " + detox_target_name_;
  RECT r2 = {40, mid_y - 105, rc.right - 40, mid_y - 45};
  DrawTextW(hdc, blocked_line.c_str(), -1, &r2,
            DT_CENTER | DT_VCENTER | DT_SINGLELINE);
  SelectObject(hdc, old_font);
  DeleteObject(title_font);

  HFONT msg_font = CreateFontW(
      26, 0, 0, 0, FW_NORMAL, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
      OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
      DEFAULT_PITCH | FF_SWISS, L"Segoe UI");
  old_font = SelectObject(hdc, msg_font);
  SetTextColor(hdc, RGB(233, 213, 255));
  RECT r3 = {80, mid_y - 30, rc.right - 80, mid_y + 35};
  DrawTextW(hdc, detox_message_.c_str(), -1, &r3,
            DT_CENTER | DT_WORDBREAK);
  SelectObject(hdc, old_font);
  DeleteObject(msg_font);

  HFONT cd_font = CreateFontW(
      34, 0, 0, 0, FW_BOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
      OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
      DEFAULT_PITCH | FF_SWISS, L"Segoe UI");
  old_font = SelectObject(hdc, cd_font);
  SetTextColor(hdc, RGB(251, 191, 36));
  std::wstring cd_line = L"Closing " + detox_target_name_ + L" in " +
                         std::to_wstring(detox_remaining_sec_) + L"s...";
  RECT r4 = {40, mid_y + 55, rc.right - 40, mid_y + 115};
  DrawTextW(hdc, cd_line.c_str(), -1, &r4,
            DT_CENTER | DT_VCENTER | DT_SINGLELINE);
  SelectObject(hdc, old_font);
  DeleteObject(cd_font);

  EndPaint(hwnd, &ps);
}

LRESULT CALLBACK KoshiraOsOverlays::DetoxWndProc(HWND hwnd, UINT msg,
                                                 WPARAM wparam, LPARAM lparam) {
  auto* self = reinterpret_cast<KoshiraOsOverlays*>(
      GetWindowLongPtrW(hwnd, GWLP_USERDATA));

  if (msg == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lparam);
    self = reinterpret_cast<KoshiraOsOverlays*>(cs->lpCreateParams);
    SetWindowLongPtrW(hwnd, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(self));
  }

  if (self == nullptr) {
    return DefWindowProcW(hwnd, msg, wparam, lparam);
  }

  switch (msg) {
    case WM_PAINT:
      self->PaintDetoxOverlay(hwnd);
      return 0;
    case WM_TIMER:
      if (wparam == kDetoxTimerId) {
        if (self->detox_remaining_sec_ <= 1) {
          self->TerminateBlockedTarget();
        } else {
          self->detox_remaining_sec_--;
          InvalidateRect(hwnd, nullptr, TRUE);
        }
      }
      return 0;
  }
  return DefWindowProcW(hwnd, msg, wparam, lparam);
}

void KoshiraOsOverlays::ShowQuickAddPopup() {
  if (quick_add_hwnd_ != nullptr) {
    SetForegroundWindow(quick_add_hwnd_);
    if (quick_add_edit_hwnd_ != nullptr) SetFocus(quick_add_edit_hwnd_);
    return;
  }

  HINSTANCE hinst = GetModuleHandleW(nullptr);
  WNDCLASSEXW wc = {};
  wc.cbSize = sizeof(wc);
  wc.style = CS_HREDRAW | CS_VREDRAW;
  wc.lpfnWndProc = QuickAddWndProc;
  wc.hInstance = hinst;
  wc.hCursor = LoadCursorW(nullptr, IDC_ARROW);
  wc.lpszClassName = kQuickAddClassName;
  RegisterClassExW(&wc);

  RECT work_area = {0, 0, 1280, 720};
  SystemParametersInfoW(SPI_GETWORKAREA, 0, &work_area, 0);
  int x = work_area.left + ((work_area.right - work_area.left) - kQuickAddWidth) / 2;
  int y = work_area.top + 110;

  quick_add_hwnd_ = CreateWindowExW(
      WS_EX_TOPMOST | WS_EX_TOOLWINDOW,
      kQuickAddClassName,
      L"Koshira Quick Add",
      WS_POPUP | WS_VISIBLE,
      x, y, kQuickAddWidth, kQuickAddHeight,
      nullptr, nullptr, hinst, this);

  if (quick_add_hwnd_ == nullptr) return;

  HRGN rgn = CreateRoundRectRgn(0, 0, kQuickAddWidth + 1, kQuickAddHeight + 1, 20, 20);
  SetWindowRgn(quick_add_hwnd_, rgn, TRUE);

  HFONT input_font = CreateFontW(
      20, 0, 0, 0, FW_NORMAL, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
      OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
      DEFAULT_PITCH | FF_SWISS, L"Segoe UI");

  quick_add_edit_hwnd_ = CreateWindowExW(
      WS_EX_CLIENTEDGE,
      L"EDIT",
      L"",
      WS_CHILD | WS_VISIBLE | ES_AUTOHSCROLL,
      18, 46, kQuickAddWidth - 184, 34,
      quick_add_hwnd_, reinterpret_cast<HMENU>(static_cast<INT_PTR>(kQuickAddEditId)),
      hinst, nullptr);

  if (quick_add_edit_hwnd_ != nullptr) {
    SendMessageW(quick_add_edit_hwnd_, WM_SETFONT,
                 reinterpret_cast<WPARAM>(input_font), TRUE);
    SetWindowLongPtrW(quick_add_edit_hwnd_, GWLP_USERDATA,
                      reinterpret_cast<LONG_PTR>(this));
    orig_edit_proc_ = reinterpret_cast<WNDPROC>(SetWindowLongPtrW(
        quick_add_edit_hwnd_, GWLP_WNDPROC,
        reinterpret_cast<LONG_PTR>(QuickAddEditSubProc)));
  }

  HWND add_btn = CreateWindowExW(
      0, L"BUTTON", L"Add",
      WS_CHILD | WS_VISIBLE | BS_DEFPUSHBUTTON,
      kQuickAddWidth - 156, 46, 68, 34,
      quick_add_hwnd_, reinterpret_cast<HMENU>(static_cast<INT_PTR>(kQuickAddAddBtnId)),
      hinst, nullptr);
  if (add_btn != nullptr) {
    SendMessageW(add_btn, WM_SETFONT, reinterpret_cast<WPARAM>(input_font), TRUE);
  }

  HWND voice_btn = CreateWindowExW(
      0, L"BUTTON", L"Mic",
      WS_CHILD | WS_VISIBLE | BS_PUSHBUTTON,
      kQuickAddWidth - 80, 46, 62, 34,
      quick_add_hwnd_, reinterpret_cast<HMENU>(static_cast<INT_PTR>(kQuickAddVoiceBtnId)),
      hinst, nullptr);
  if (voice_btn != nullptr) {
    SendMessageW(voice_btn, WM_SETFONT, reinterpret_cast<WPARAM>(input_font), TRUE);
  }

  SetForegroundWindow(quick_add_hwnd_);
  if (quick_add_edit_hwnd_ != nullptr) {
    SetFocus(quick_add_edit_hwnd_);
  }
}

void KoshiraOsOverlays::HideQuickAddPopup() {
  if (quick_add_hwnd_ != nullptr) {
    DestroyWindow(quick_add_hwnd_);
    quick_add_hwnd_ = nullptr;
    quick_add_edit_hwnd_ = nullptr;
    orig_edit_proc_ = nullptr;
  }
}

void KoshiraOsOverlays::SubmitQuickAddFromEdit() {
  if (quick_add_edit_hwnd_ == nullptr) return;
  wchar_t buf[1024] = {0};
  GetWindowTextW(quick_add_edit_hwnd_, buf, 1023);
  std::string utf8 = WideToUtf8(std::wstring(buf));
  HideQuickAddPopup();
  if (!utf8.empty() && channel_) {
    channel_->InvokeMethod(
        "onQuickAddSubmitted",
        std::make_unique<flutter::EncodableValue>(utf8));
  }
}

void KoshiraOsOverlays::PaintQuickAddPopup(HWND hwnd) {
  PAINTSTRUCT ps;
  HDC hdc = BeginPaint(hwnd, &ps);
  RECT rc;
  GetClientRect(hwnd, &rc);

  HBRUSH bg = CreateSolidBrush(RGB(34, 18, 62));
  FillRect(hdc, &rc, bg);
  DeleteObject(bg);

  HPEN border_pen = CreatePen(PS_SOLID, 2, RGB(168, 85, 247));
  HGDIOBJ old_pen = SelectObject(hdc, border_pen);
  HGDIOBJ old_brush = SelectObject(hdc, GetStockObject(NULL_BRUSH));
  RoundRect(hdc, 1, 1, rc.right - 1, rc.bottom - 1, 18, 18);
  SelectObject(hdc, old_brush);
  SelectObject(hdc, old_pen);
  DeleteObject(border_pen);

  SetBkMode(hdc, TRANSPARENT);
  HFONT title_font = CreateFontW(
      15, 0, 0, 0, FW_SEMIBOLD, FALSE, FALSE, FALSE, DEFAULT_CHARSET,
      OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
      DEFAULT_PITCH | FF_SWISS, L"Segoe UI");
  HGDIOBJ old_font = SelectObject(hdc, title_font);
  SetTextColor(hdc, RGB(216, 180, 254));
  RECT trc = {18, 12, rc.right - 18, 38};
  DrawTextW(hdc, L"Koshira Quick Add (Ctrl+Shift+K)  ·  Enter to save  ·  Esc to close",
            -1, &trc, DT_LEFT | DT_VCENTER | DT_SINGLELINE);
  SelectObject(hdc, old_font);
  DeleteObject(title_font);

  EndPaint(hwnd, &ps);
}

LRESULT CALLBACK KoshiraOsOverlays::QuickAddEditSubProc(HWND hwnd, UINT msg,
                                                        WPARAM wparam,
                                                        LPARAM lparam) {
  auto* self = reinterpret_cast<KoshiraOsOverlays*>(
      GetWindowLongPtrW(hwnd, GWLP_USERDATA));
  if (self != nullptr) {
    if (msg == WM_KEYDOWN) {
      if (wparam == VK_RETURN) {
        self->SubmitQuickAddFromEdit();
        return 0;
      }
      if (wparam == VK_ESCAPE) {
        self->HideQuickAddPopup();
        return 0;
      }
    }
    if (self->orig_edit_proc_ != nullptr) {
      return CallWindowProcW(self->orig_edit_proc_, hwnd, msg, wparam, lparam);
    }
  }
  return DefWindowProcW(hwnd, msg, wparam, lparam);
}

LRESULT CALLBACK KoshiraOsOverlays::QuickAddWndProc(HWND hwnd, UINT msg,
                                                    WPARAM wparam,
                                                    LPARAM lparam) {
  auto* self = reinterpret_cast<KoshiraOsOverlays*>(
      GetWindowLongPtrW(hwnd, GWLP_USERDATA));

  if (msg == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lparam);
    self = reinterpret_cast<KoshiraOsOverlays*>(cs->lpCreateParams);
    SetWindowLongPtrW(hwnd, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(self));
  }

  if (self == nullptr) {
    return DefWindowProcW(hwnd, msg, wparam, lparam);
  }

  switch (msg) {
    case WM_PAINT:
      self->PaintQuickAddPopup(hwnd);
      return 0;
    case WM_COMMAND: {
      int id = LOWORD(wparam);
      if (id == kQuickAddAddBtnId) {
        self->SubmitQuickAddFromEdit();
        return 0;
      }
      if (id == kQuickAddVoiceBtnId) {
        self->HideQuickAddPopup();
        if (self->channel_) {
          self->channel_->InvokeMethod(
              "onQuickAddVoiceRequested",
              std::make_unique<flutter::EncodableValue>(true));
        }
        return 0;
      }
      break;
    }
    case WM_KEYDOWN:
      if (wparam == VK_ESCAPE) {
        self->HideQuickAddPopup();
        return 0;
      }
      break;
  }
  return DefWindowProcW(hwnd, msg, wparam, lparam);
}
