#define WIN32_LEAN_AND_MEAN
#define _WIN32_WINNT 0x0A00
#include <windows.h>
#include "../ink.h"
#include <commctrl.h>
#include <shlobj.h>
#include <math.h>
#include <mmsystem.h>
#include <process.h>

// Only the UI thread reads user input. Audio and inference have one worker.
enum { KEY = WM_APP + 1, DONE, LEVEL, REST = 1, INSERT = 2, FRAME = 3 };
static HWND panel, front, field;
static bool active, finishing, canceled, broken;
static volatile LONG stop;
static char *pending;
static const WCHAR *notice;
static int waits;
// Where the last words went, and whether a key was pressed since.
static HWND last_field;
static bool typed = true;
static void redraw(const WCHAR *s);
#include "guide.h"
#include "setup.h"
static InkBar edge;
static unsigned char level;
static ULONGLONG last;
static bool animating;
static double scale;
static HFONT font;
static void redraw(const WCHAR *s) {
  notice = s;
  KillTimer(panel, REST);
  if (s)
    SetTimer(panel, REST, 2300, NULL);
  RECT work;
  SystemParametersInfoW(SPI_GETWORKAREA, 0, &work, 0);
  if (!active || finishing) {
    KillTimer(panel, FRAME);
    animating = false;
    level = 0;
  }
  edge = ink_bar(edge, ink_mode(), level, 0);
  int width = (int)((s ? 250 : 10) * scale),
      height = (int)((s ? 44 : 78) * scale);
  SetLayeredWindowAttributes(panel, RGB(1, 2, 3), s || active ? 255 : 46,
                             LWA_COLORKEY | LWA_ALPHA);
  SetWindowPos(panel, HWND_TOPMOST, work.right - width,
               work.bottom - height / 2 - (int)(92 * scale), width, height,
               SWP_NOACTIVATE | SWP_SHOWWINDOW);
  InvalidateRect(panel, NULL, FALSE);
}
static void paint(void) {
  PAINTSTRUCT ps;
  HDC dc = BeginPaint(panel, &ps);
  RECT r;
  GetClientRect(panel, &r);
  SelectObject(dc, GetStockObject(DC_BRUSH));
  SelectObject(dc, GetStockObject(NULL_PEN));
  if (notice) {
    SetDCBrushColor(dc, RGB(11, 12, 14));
    FillRect(dc, &r, GetStockObject(DC_BRUSH));
    SetTextColor(dc, RGB(255, 255, 255));
    SetBkMode(dc, TRANSPARENT);
    SelectObject(dc, font);
    DrawTextW(dc, notice, -1, &r, DT_SINGLELINE | DT_VCENTER | DT_CENTER);
  } else {
    SetDCBrushColor(dc, RGB(1, 2, 3));
    FillRect(dc, &r, GetStockObject(DC_BRUSH));
    SetDCBrushColor(dc, active ? RGB(255, 75, 19) : RGB(115, 117, 125));
    int w = (int)round(edge.width * scale), h = (int)round(edge.length * scale);
    int x = r.right - (int)(3 * scale) - w / 2, y = (r.bottom - h) / 2;
    RoundRect(dc, x, y, x + w, y + h, w, w);
  }
  EndPaint(panel, &ps);
}
static HWND focus(HWND app) {
  GUITHREADINFO info = {.cbSize = sizeof(info)};
  if (!app || !GetGUIThreadInfo(GetWindowThreadProcessId(app, NULL), &info) ||
      !info.hwndFocus)
    return NULL;
  WCHAR kind[64] = {0};
  GetClassNameW(info.hwndFocus, kind, 64);
  if (!lstrcmpiW(kind, L"Edit") &&
      (GetWindowLongW(info.hwndFocus, GWL_STYLE) & ES_PASSWORD))
    return NULL;
  return info.hwndFocus;
}
static bool modified(void) {
  return (GetAsyncKeyState(VK_CONTROL) | GetAsyncKeyState(VK_SHIFT) |
          GetAsyncKeyState(VK_MENU) | GetAsyncKeyState(VK_LWIN) |
          GetAsyncKeyState(VK_RWIN)) &
         0x8000;
}
static bool press(INPUT *events, UINT count) {
  return front == GetForegroundWindow() && field == focus(front) &&
         !modified() && SendInput(count, events, sizeof(INPUT)) == count;
}
// Words that couldn't be typed are never thrown away.
static bool keep(const char *s) {
  int n = MultiByteToWideChar(CP_UTF8, 0, s, -1, NULL, 0);
  HGLOBAL memory = n > 1 ? GlobalAlloc(GMEM_MOVEABLE, n * sizeof(WCHAR)) : NULL;
  if (!memory)
    return false;
  MultiByteToWideChar(CP_UTF8, 0, s, -1, GlobalLock(memory), n);
  GlobalUnlock(memory);
  // Another app may have the clipboard open for a moment.
  for (int i = 0; i < 10; i++, Sleep(20))
    if (OpenClipboard(panel)) {
      EmptyClipboard();
      bool ok = SetClipboardData(CF_UNICODETEXT, memory) != NULL;
      CloseClipboard();
      if (ok)
        return true;
      break;
    }
  GlobalFree(memory);
  return false;
}
static bool insert(const char *s) {
  int n = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s, -1, NULL, 0);
  if (n <= 1 || n > 1000000)
    return false;
  WCHAR *buf = malloc(n * sizeof(*buf));
  if (!buf)
    return false;
  if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s, -1, buf, n)) {
    free(buf);
    return false;
  }
  bool ok = true;
  // Two dictations in a row need a space between them. The low bit says that the
  // mouse was clicked since we last asked.
  bool clicked = GetAsyncKeyState(VK_LBUTTON) & 1;
  if (last_field == field && !typed && !clicked && !wcschr(L",.!?;:)", *buf)) {
    INPUT space[2] = {{.type = INPUT_KEYBOARD}, {.type = INPUT_KEYBOARD}};
    space[0].ki.wScan = space[1].ki.wScan = L' ';
    space[0].ki.dwFlags = KEYEVENTF_UNICODE;
    space[1].ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;
    ok = press(space, 2);
  }
  for (int pos = 0; pos < n - 1 && ok;) {
    INPUT events[128] = {0};
    UINT count = 0;
    while (pos < n - 1 && count < 126) {
      WCHAR ch = buf[pos++];
      if (ch < 32)
        ch = L' ';
      events[count].type = INPUT_KEYBOARD;
      events[count].ki.wScan = ch;
      events[count].ki.dwFlags = KEYEVENTF_UNICODE;
      events[count + 1] = events[count];
      events[count + 1].ki.dwFlags |= KEYEVENTF_KEYUP;
      count += 2;
      if (IS_HIGH_SURROGATE(ch))
        continue;
    }
    ok = press(events, count);
  }
  last_field = ok ? field : NULL;
  typed = false;
  free(buf);
  return ok;
}
static unsigned __stdcall capture(void *unused) {
  // WinMM negotiates 16 kHz with the system mixer, even on 48 kHz microphones.
  enum { N = 32, FRAMES = 320 };
  int16_t samples[N][FRAMES];
  WAVEHDR buffers[N] = {0};
  UINT prepared = 0;
  WAVEFORMATEX fmt = {WAVE_FORMAT_PCM, 1, 16000, 32000, 2, 16, 0};
  HANDLE event = CreateEventW(NULL, FALSE, FALSE, NULL);
  HWAVEIN mic = NULL;
  void *session = ink_start();
  bool bad = !session || !event ||
             waveInOpen(&mic, WAVE_MAPPER, &fmt, (DWORD_PTR)event, 0,
                        CALLBACK_EVENT) != MMSYSERR_NOERROR;
  for (int i = 0; i < N && !bad; i++) {
    WAVEHDR *b = &buffers[i];
    b->lpData = (char *)samples[i];
    b->dwBufferLength = sizeof(samples[i]);
    if (waveInPrepareHeader(mic, b, sizeof(*b)) != MMSYSERR_NOERROR) {
      bad = true;
      break;
    }
    prepared++;
    bad = waveInAddBuffer(mic, b, sizeof(*b)) != MMSYSERR_NOERROR;
  }
  if (!bad)
    bad = waveInStart(mic) != MMSYSERR_NOERROR;
  int index = 0;
  bool draining = false;
  while (!bad) {
    LONG end = InterlockedCompareExchange(&stop, 0, 0);
    if (end == 2)
      break;
    if (end && !draining) {
      waveInReset(mic);
      draining = true;
    }
    WAVEHDR *b = &buffers[index % N];
    if (!(b->dwFlags & WHDR_DONE)) {
      if (draining)
        break;
      bad = WaitForSingleObject(event, 2000) != WAIT_OBJECT_0;
      continue;
    }
    if (!draining && index >= N &&
        (buffers[(index + N - 1) % N].dwFlags & WHDR_DONE)) {
      bad = true;
      break;
    }
    UINT n = b->dwBytesRecorded / 2;
    if (!n && draining)
      break;
    float f[FRAMES];
    for (UINT i = 0; i < n; i++)
      f[i] = samples[index % N][i] / 32768.f;
    if (n) {
      int bars = ink_level(session, f, n);
      if (bars >= 0)
        PostMessageW(panel, LEVEL, (WPARAM)bars, 0);
      ink_push(session, f, n);
    }
    index++;
    b->dwBytesRecorded = 0;
    if (!draining)
      bad = waveInAddBuffer(mic, b, sizeof(*b)) != MMSYSERR_NOERROR;
    else
      b->dwFlags &= ~WHDR_DONE;
  }
  if (mic) {
    waveInReset(mic);
    for (UINT i = 0; i < prepared; i++)
      waveInUnprepareHeader(mic, &buffers[i], sizeof(WAVEHDR));
    waveInClose(mic);
  }
  if (event)
    CloseHandle(event);
  // Keep what was said before the microphone went away.
  char *text = ink_stop(session, InterlockedCompareExchange(&stop, 0, 0) == 2);
  PostMessageW(panel, DONE, bad, (LPARAM)text);
  return 0;
}
static void reset(const WCHAR *s) {
  KillTimer(panel, INSERT);
  ink_free(pending);
  pending = NULL;
  active = finishing = false;
  ink_event(INK_RESET);
  redraw(s);
}
static void input(int e) {
  if (active && e == INK_ESCAPE) {
    canceled = finishing = true;
    InterlockedExchange(&stop, 2);
    redraw(NULL);
    return;
  }
  if (finishing)
    return;
  switch (ink_event(e)) {
  case INK_NONE:
    if (e == INK_HANDS_FREE)
      redraw(NULL);
    break;
  case INK_START: {
    front = GetForegroundWindow();
    field = focus(front);
    if (!field || front == panel) {
      reset(L"Focus a text field");
      return;
    }
    active = true;
    canceled = false;
    level = 0;
    InterlockedExchange(&stop, 0);
    redraw(NULL);
    HANDLE thread = (HANDLE)_beginthreadex(NULL, 0, capture, NULL, 0, NULL);
    if (thread)
      CloseHandle(thread);
    else
      reset(L"Microphone unavailable");
    break;
  }
  case INK_FINISH:
    finishing = true;
    InterlockedExchange(&stop, 1);
    redraw(NULL);
    break;
  }
}
// We hide the Windows key from the system during our shortcut. If another key
// follows, it was Ctrl + Windows + arrow or the like: hand the whole of it over.
static void replay(WORD win, const KBDLLHOOKSTRUCT *k) {
  INPUT keys[2] = {{.type = INPUT_KEYBOARD}, {.type = INPUT_KEYBOARD}};
  keys[0].ki.wVk = win;
  keys[0].ki.dwFlags = KEYEVENTF_EXTENDEDKEY;
  keys[1].ki.wVk = (WORD)k->vkCode;
  keys[1].ki.wScan = (WORD)k->scanCode;
  keys[1].ki.dwFlags = k->flags & LLKHF_EXTENDED ? KEYEVENTF_EXTENDEDKEY : 0;
  SendInput(2, keys, sizeof(INPUT));
}
static LRESULT CALLBACK hook(int code, WPARAM msg, LPARAM data) {
  static WORD which;
  static bool ctrl, win, space, swallow;
  if (code == HC_ACTION) {
    KBDLLHOOKSTRUCT *k = (void *)data;
    if (!(k->flags & LLKHF_INJECTED)) {
      bool was = ctrl && win, down = !(k->flags & LLKHF_UP);
      switch (k->vkCode) {
      case VK_LCONTROL:
      case VK_RCONTROL:
        ctrl = down;
        break;
      case VK_LWIN:
      case VK_RWIN:
        win = down;
        which = (WORD)k->vkCode;
        if (down && ctrl)
          swallow = true;
        if (was != (ctrl && win))
          PostMessageW(panel, KEY, was ? INK_UP : INK_DOWN, 0);
        if (swallow) {
          if (!down)
            swallow = false;
          return 1;
        }
        goto pass;
      case VK_SPACE:
        typed |= down && !was;
        if (was || space) {
          if (down && !space)
            PostMessageW(panel, KEY, INK_HANDS_FREE, 0);
          space = down;
          return 1;
        }
        break;
      case VK_ESCAPE:
        if (active && down) {
          PostMessageW(panel, KEY, INK_ESCAPE, 0);
          return 1;
        }
        break;
      default:
        typed |= down;
        if (was && down) {
          PostMessageW(panel, KEY, INK_ESCAPE, 0);
          if (swallow) {
            swallow = false;
            replay(which, k);
            return 1;
          }
        }
      }
      if (was != (ctrl && win))
        PostMessageW(panel, KEY, was ? INK_UP : INK_DOWN, 0);
    }
  }
pass:
  return CallNextHookEx(NULL, code, msg, data);
}
static LRESULT CALLBACK proc(HWND w, UINT msg, WPARAM wp, LPARAM lp) {
  if (taskbar_created && msg == taskbar_created) {
    add_icon();
    return 0;
  }
  switch (msg) {
  case TRAY:
    if (lp == WM_RBUTTONUP || lp == WM_LBUTTONUP)
      menu();
    return 0;
  case WM_PAINT:
    paint();
    return 0;
  case WM_MOUSEACTIVATE:
    return MA_NOACTIVATE;
  case WM_LBUTTONDOWN:
    input(INK_CLICK);
    return 0;
  case WM_RBUTTONUP:
    menu();
    return 0;
  case WM_DESTROY:
    Shell_NotifyIconW(NIM_DELETE, &ni);
    PostQuitMessage(0);
    return 0;
  case KEY:
    if (!guiding)
      input(wp);
    return 0;
  case LEVEL:
    if (active && !finishing) {
      level = (unsigned char)wp;
      if (!animating) {
        last = GetTickCount64();
        animating = SetTimer(w, FRAME, 16, NULL) != 0;
      }
    }
    return 0;
  case DONE:
    pending = (char *)lp;
    if (canceled)
      reset(NULL);
    else if (!pending || !*pending)
      reset(wp ? L"Check microphone access" : L"No speech heard");
    else {
      waits = 0;
      broken = wp;
      finishing = true;
      SetTimer(w, INSERT, 10, NULL);
    }
    return 0;
  case WM_TIMER:
    if (wp == FRAME && animating) {
      ULONGLONG now = GetTickCount64();
      if (now == last)
        return 0;
      double old = edge.length;
      edge = ink_bar(edge, ink_mode(), level, (now - last) / 1000.);
      last = now;
      if (edge.length == old) {
        KillTimer(w, FRAME);
        animating = false;
      }
      InvalidateRect(w, NULL, FALSE);
    } else if (wp == REST)
      redraw(NULL);
    else if (wp == INSERT && pending) {
      if (canceled)
        reset(NULL);
      else if (!modified() || ++waits > 60) {
        if (!modified() && insert(pending))
          reset(broken ? L"Microphone disconnected" : NULL);
        else
          reset(keep(pending) ? L"Copied. Press Ctrl + V"
                              : L"Couldn\u2019t type or copy");
      }
    }
    return 0;
  }
  return DefWindowProcW(w, msg, wp, lp);
}
int WINAPI wWinMain(HINSTANCE app, HINSTANCE prev, LPWSTR cmd, int show) {
  HANDLE lock = CreateMutexW(NULL, FALSE, L"Local\\CleansealInk");
  if (!lock || GetLastError() == ERROR_ALREADY_EXISTS)
    return 0;
  if (!setup()) {
    MessageBoxW(
        NULL,
        L"The language file is missing or damaged. Keep the Setup folder "
        L"beside Ink.exe, or install Ink again.",
        L"Ink could not load its language", MB_ICONERROR);
    return 1;
  }
  scale = GetDpiForSystem() / 96.;
  font = CreateFontW(-(int)(14 * scale), 0, 0, 0, FW_NORMAL, 0, 0, 0,
                     DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"Segoe UI");
  WNDCLASSW wc = {.lpfnWndProc = proc,
                  .hIcon = LoadIconW(app, MAKEINTRESOURCEW(2)),
                  .hInstance = app,
                  .hCursor = LoadCursorW(NULL, IDC_HAND),
                  .lpszClassName = L"InkButton"};
  RegisterClassW(&wc);
  panel = CreateWindowExW(
      WS_EX_LAYERED | WS_EX_TOOLWINDOW | WS_EX_TOPMOST | WS_EX_NOACTIVATE,
      wc.lpszClassName, L"Ink", WS_POPUP, 0, 0, 72, 44, NULL, NULL, app, NULL);
  if (!panel)
    return 1;
  taskbar_created = RegisterWindowMessageW(L"TaskbarCreated");
  add_icon();
  HHOOK keyboard = SetWindowsHookExW(WH_KEYBOARD_LL, hook, app, 0);
  redraw(keyboard ? NULL : L"Shortcut unavailable");
  MSG msg;
  while (GetMessageW(&msg, NULL, 0, 0) > 0) {
    TranslateMessage(&msg);
    DispatchMessageW(&msg);
  }
  if (keyboard)
    UnhookWindowsHookEx(keyboard);
  CloseHandle(lock);
  return 0;
}
