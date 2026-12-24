#ifndef RUNNER_KOSHIRA_OS_OVERLAYS_H_
#define RUNNER_KOSHIRA_OS_OVERLAYS_H_

#include <flutter/binary_messenger.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <windows.h>

#include <memory>
#include <string>

class KoshiraOsOverlays {
 public:
  explicit KoshiraOsOverlays(HWND main_hwnd);
  ~KoshiraOsOverlays();

  void RegisterChannel(flutter::BinaryMessenger* messenger);
  void NotifyWindowMinimized(bool minimized);
  void HandleHotKey(int hotkey_id);

  void ShowQuickAddPopup();
  void HideQuickAddPopup();

  void ShowOrUpdateFloatingTimer(const std::wstring& time_text,
                                 const std::wstring& label);
  void HideFloatingTimer();

  void ShowDetoxCountdownAndKill(DWORD target_pid,
                                 const std::wstring& target_name,
                                 const std::wstring& message,
                                 int countdown_seconds);
  void HideDetoxOverlay();

 private:
  static LRESULT CALLBACK FloatingWndProc(HWND hwnd, UINT msg, WPARAM wparam,
                                          LPARAM lparam);
  static LRESULT CALLBACK DetoxWndProc(HWND hwnd, UINT msg, WPARAM wparam,
                                       LPARAM lparam);
  static LRESULT CALLBACK QuickAddWndProc(HWND hwnd, UINT msg, WPARAM wparam,
                                          LPARAM lparam);
  static LRESULT CALLBACK QuickAddEditSubProc(HWND hwnd, UINT msg,
                                              WPARAM wparam, LPARAM lparam);

  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void PaintFloatingTimer(HWND hwnd);
  void PaintDetoxOverlay(HWND hwnd);
  void PaintQuickAddPopup(HWND hwnd);
  void SubmitQuickAddFromEdit();
  void RestoreMainWindow();
  void TerminateBlockedTarget();

  static std::wstring Utf8ToWide(const std::string& utf8);
  static std::string WideToUtf8(const std::wstring& wide);

  HWND main_hwnd_ = nullptr;
  HWND floating_hwnd_ = nullptr;
  HWND detox_hwnd_ = nullptr;
  HWND quick_add_hwnd_ = nullptr;
  HWND quick_add_edit_hwnd_ = nullptr;
  WNDPROC orig_edit_proc_ = nullptr;
  bool hotkey_registered_ = false;

  std::wstring timer_text_ = L"25:00";
  std::wstring timer_label_ = L"Research Mode";
  bool dragging_ = false;
  bool moved_during_drag_ = false;
  POINT drag_start_cursor_ = {0, 0};
  POINT drag_start_window_ = {0, 0};

  DWORD detox_target_pid_ = 0;
  std::wstring detox_target_name_;
  std::wstring detox_message_;
  int detox_remaining_sec_ = 5;

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_KOSHIRA_OS_OVERLAYS_H_
