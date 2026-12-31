#define WIN32_LEAN_AND_MEAN
#define _WIN32_WINNT 0x0A00
#include <windows.h>
#include "../ink.h"
#include "setup.h"
#include <math.h>
#include <mmsystem.h>
#include <process.h>

// Only the UI thread reads user input. Audio and inference have one worker.
enum { KEY = WM_APP + 1, DONE, LEVEL, REST = 1, INSERT = 2 };
static HWND panel, front, field;
static bool active, finishing, canceled;
static volatile LONG stop;
static char *pending;
static const WCHAR *notice;
static int meter, waits;
static double scale;
static void redraw(const WCHAR *s) {
  notice = s;
  KillTimer(panel, REST);
  if (s)
    SetTimer(panel, REST, 2300, NULL);
  RECT work;
  SystemParametersInfoW(SPI_GETWORKAREA, 0, &work, 0);
  int width = (int)((s ? 240 : 72) * scale), height = (int)(44 * scale);
  SetWindowRgn(
      panel,
      CreateRoundRectRgn(0, 0, width + 1, height + 1, 14 * scale, 14 * scale),
      FALSE);
  SetWindowPos(panel, HWND_TOPMOST, (work.left + work.right - width) / 2,
               work.bottom - height - (int)(24 * scale), width, height,
               SWP_NOACTIVATE | SWP_SHOWWINDOW);
  InvalidateRect(panel, NULL, FALSE);
}
static void pill(HDC dc, int x, int y, int w, int h, COLORREF color) {
  SetDCBrushColor(dc, color);
  RoundRect(dc, x - w / 2, y - h / 2, x - w / 2 + w, y - h / 2 + h, w, w);
}
static void paint(void) {
  PAINTSTRUCT ps;
  HDC dc = BeginPaint(panel, &ps);
  RECT r;
  GetClientRect(panel, &r);
  SetMapMode(dc, MM_ANISOTROPIC);
  SetWindowExtEx(dc, notice ? 240 : 72, 44, NULL);
  SetViewportExtEx(dc, r.right, r.bottom, NULL);
  SelectObject(dc, GetStockObject(DC_BRUSH));
  SelectObject(dc, GetStockObject(NULL_PEN));
  const COLORREF ink = RGB(11, 12, 14), white = RGB(255, 255, 255);
  SetDCBrushColor(dc, ink);
  Rectangle(dc, 0, 0, notice ? 240 : 72, 44);
  if (notice) {
    SetTextColor(dc, white);
    SetBkMode(dc, TRANSPARENT);
    RECT bounds = {0, 0, 240, 44};
    DrawTextW(dc, notice, -1, &bounds, DT_SINGLELINE | DT_VCENTER | DT_CENTER);
  } else if (finishing) {
    for (int i = -1; i <= 1; i++)
      pill(dc, 36 + i * 8, 22, 4, 4, white);
  } else if (active) {
    int bars[] = {8, 16, 26, 14, 9};
    for (int i = 0; i < 5; i++)
      pill(dc, 22 + 7 * i, i == 2 ? 19 : 23, 5,
           5 + (bars[i] - 5) * (.2 + .008 * meter),
           i == 2 ? RGB(255, 75, 19) : white);
  } else {
    pill(dc, 36, 30, 2, 6, white);
    pill(dc, 36, 21, 16, 16, white);
    pill(dc, 36, 19, 13, 16, ink);
    pill(dc, 36, 19, 8, 14, white);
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
    ok = front == GetForegroundWindow() && field == focus(front) &&
         !modified() && SendInput(count, events, sizeof(INPUT)) == count;
  }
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
    double energy = 0;
    for (UINT i = 0; i < n; i++) {
      f[i] = samples[index % N][i] / 32768.f;
      energy += f[i] * f[i];
    }
    if (n) {
      ink_push(session, f, n);
      if (index % 3 == 0)
        PostMessageW(panel, LEVEL, (WPARAM)fmin(100, 1200 * sqrt(energy / n)),
                     0);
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
  char *text =
      ink_stop(session, bad || InterlockedCompareExchange(&stop, 0, 0) == 2);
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
  case INK_START: {
    front = GetForegroundWindow();
    field = focus(front);
    if (!field || front == panel) {
      reset(L"Focus a text field");
      return;
    }
    active = true;
    canceled = false;
    meter = 0;
    InterlockedExchange(&stop, 0);
    redraw(NULL);
    HANDLE thread = (HANDLE)_beginthreadex(NULL, 0, capture, NULL, 0, NULL);
    if (thread)
      CloseHandle(thread);
    else
      reset(L"Audio unavailable");
    break;
  }
  case INK_FINISH:
    finishing = true;
    InterlockedExchange(&stop, 1);
    redraw(NULL);
    break;
  }
}
static LRESULT CALLBACK hook(int code, WPARAM msg, LPARAM data) {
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
        if (was && down)
          PostMessageW(panel, KEY, INK_ESCAPE, 0);
      }
      if (was != (ctrl && win))
        PostMessageW(panel, KEY, was ? INK_UP : INK_DOWN, 0);
    }
  }
pass:
  return CallNextHookEx(NULL, code, msg, data);
}
static LRESULT CALLBACK proc(HWND w, UINT msg, WPARAM wp, LPARAM lp) {
  switch (msg) {
  case WM_PAINT:
    paint();
    return 0;
  case WM_MOUSEACTIVATE:
    return MA_NOACTIVATE;
  case WM_LBUTTONDOWN:
    input(INK_CLICK);
    return 0;
  case WM_RBUTTONUP:
    if (!active)
      DestroyWindow(w);
    return 0;
  case WM_DESTROY:
    PostQuitMessage(0);
    return 0;
  case KEY:
    input(wp);
    return 0;
  case LEVEL:
    meter = (int)wp;
    if (active)
      InvalidateRect(w, NULL, FALSE);
    return 0;
  case DONE:
    pending = (char *)lp;
    if (canceled)
      reset(NULL);
    else if (wp)
      reset(L"Audio interrupted");
    else if (!pending || !*pending)
      reset(L"No speech heard");
    else {
      waits = 0;
      finishing = true;
      SetTimer(w, INSERT, 10, NULL);
    }
    return 0;
  case WM_TIMER:
    if (wp == REST)
      redraw(NULL);
    else if (wp == INSERT && pending) {
      if (canceled)
        reset(NULL);
      else if (modified()) {
        if (++waits > 60)
          reset(L"Release keys");
      } else
        reset(insert(pending) ? NULL : L"Check focus or access");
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
        L"Keep the original Setup folder beside Ink.exe for first launch.",
        L"Ink could not load its language", MB_ICONERROR);
    return 1;
  }
  scale = GetDpiForSystem() / 96.;
  WNDCLASSW wc = {.lpfnWndProc = proc,
                  .hIcon = LoadIconW(app, MAKEINTRESOURCEW(2)),
                  .hInstance = app,
                  .hCursor = LoadCursorW(NULL, IDC_HAND),
                  .lpszClassName = L"InkButton"};
  RegisterClassW(&wc);
  panel = CreateWindowExW(WS_EX_TOOLWINDOW | WS_EX_TOPMOST | WS_EX_NOACTIVATE,
                          wc.lpszClassName, L"Ink", WS_POPUP, 0, 0, 72, 44,
                          NULL, NULL, app, NULL);
  if (!panel)
    return 1;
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
