#include <shellapi.h>
// Shell_NotifyIcon belongs to the UI thread and is recreated after Explorer
// restarts.
enum { TRAY = WM_APP + 9, GUIDE = 401, QUIT_INK, ENGLISH, HINDI };
static UINT taskbar_created;
static NOTIFYICONDATAW ni;
static void add_icon(void) {
  ni.cbSize = sizeof ni;
  ni.hWnd = panel;
  ni.uID = 1;
  ni.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
  ni.uCallbackMessage = TRAY;
  ni.hIcon = LoadIconW(GetModuleHandleW(NULL), MAKEINTRESOURCEW(2));
  lstrcpyW(ni.szTip, L"Ink by Cleanseal");
  Shell_NotifyIconW(NIM_ADD, &ni);
}
static HRESULT CALLBACK animate_intro(HWND w, UINT event, WPARAM elapsed,
                                      LPARAM unused, LONG_PTR data) {
  BOOL motion = TRUE;
  if (event == TDN_CREATED &&
      SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, &motion, 0) &&
      motion) {
    SetWindowLongPtrW(w, GWL_EXSTYLE,
                      GetWindowLongPtrW(w, GWL_EXSTYLE) | WS_EX_LAYERED);
    SetLayeredWindowAttributes(w, 0, 90, LWA_ALPHA);
  } else if (event == TDN_TIMER &&
             (GetWindowLongPtrW(w, GWL_EXSTYLE) & WS_EX_LAYERED)) {
    SetLayeredWindowAttributes(
        w, 0, elapsed >= 350 ? 255 : 90 + elapsed * 165 / 350, LWA_ALPHA);
    if (elapsed >= 350)
      SetWindowLongPtrW(w, GWL_EXSTYLE,
                        GetWindowLongPtrW(w, GWL_EXSTYLE) & ~WS_EX_LAYERED);
  }
  return S_OK;
}
static bool guide(bool welcome) {
  TASKDIALOG_BUTTON actions[] = {{101, welcome ? L"Continue" : L"Got it"},
                                 {102, L"Microphone settings"}};
  TASKDIALOGCONFIG cfg = {
      .cbSize = sizeof cfg,
      .dwFlags = TDF_ALLOW_DIALOG_CANCELLATION | TDF_CALLBACK_TIMER,
      .pszWindowTitle = L"Ink by Cleanseal",
      .hInstance = GetModuleHandleW(NULL),
      .pszMainIcon = MAKEINTRESOURCEW(2),
      .pszMainInstruction =
          welcome ? L"Welcome to Ink." : L"Set up dictation on Windows",
      .pszContent =
          welcome
              ? L"Thanks for installing Ink. Speak where you’d type. Your "
                L"voice is transcribed on this PC, even offline.\n\nThe orange "
                L"line grows as you speak. A thicker line means hands-free."
              : L"1. Open Microphone settings. Enable microphone access and "
                L"allow desktop apps to use your microphone. Choose your input "
                L"under System → Sound.\n\n2. Click a text field. Hold Ctrl + "
                L"Windows, speak and release. Add Space for hands-free. Press "
                L"Esc to cancel.\n\n3. Right-click Ink in the notification "
                L"area or at the screen edge to return here or quit.",
      .pfCallback = animate_intro,
      .cButtons = welcome ? 1 : 2,
      .pButtons = actions,
      .nDefaultButton = 101};
  int selected = 0;
  do {
    if (FAILED(TaskDialogIndirect(&cfg, &selected, NULL, NULL)))
      return false;
    if (selected == 102)
      ShellExecuteW(NULL, L"open", L"ms-settings:privacy-microphone", NULL,
                    NULL, SW_SHOWNORMAL);
  } while (selected == 102);
  return selected == 101;
}
static bool guiding;
static int lang;
static bool change(int to);
static void menu(void) {
  if (guiding)
    return;
  HMENU m = CreatePopupMenu();
  const WCHAR *names[] = {L"English", L"हिन्दी (Hindi)"};
  for (int i = 0; i < 2; i++)
    AppendMenuW(m,
                (active ? MF_GRAYED : MF_STRING) |
                    (i == lang ? MF_CHECKED : MF_UNCHECKED),
                ENGLISH + i, names[i]);
  AppendMenuW(m, MF_SEPARATOR, 0, NULL);
  AppendMenuW(m, active ? MF_GRAYED : MF_STRING, GUIDE,
              L"Setup && Microphone…");
  AppendMenuW(m, MF_SEPARATOR, 0, NULL);
  AppendMenuW(m, MF_STRING, QUIT_INK, L"Quit Ink");
  POINT pt;
  GetCursorPos(&pt);
  SetForegroundWindow(panel);
  UINT choice = TrackPopupMenu(m, TPM_RETURNCMD | TPM_RIGHTBUTTON, pt.x, pt.y,
                               0, panel, NULL);
  DestroyMenu(m);
  PostMessageW(panel, WM_NULL, 0, 0);
  if (choice == QUIT_INK)
    DestroyWindow(panel);
  else if ((choice == ENGLISH || choice == HINDI) && !active &&
           (int)choice - ENGLISH != lang)
    redraw(!change(choice - ENGLISH) ? L"Setup folder not found"
           : choice == HINDI         ? L"Now listening for Hindi"
                                     : L"Now listening for English");
  else if (choice == GUIDE && !active) {
    guiding = true;
    guide(false);
    guiding = false;
  }
}
