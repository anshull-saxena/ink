#pragma once
#include <stdint.h>
#include <stdbool.h>
// All events go to the UI thread. Do not send auto-repeats.
enum { INK_DOWN=1, INK_UP, INK_HANDS_FREE, INK_CLICK, INK_ESCAPE, INK_RESET, INK_SHORT_TAP };
enum { INK_NONE=0, INK_START, INK_FINISH, INK_CANCEL };
uint8_t ink_event(uint8_t event);
// Only pass the verified installed pack. Use one serial queue for all decode calls.
bool ink_load(const char *path, const char *language);
void *ink_start(void);
// Before ink_push: 15 heights, newest in low nibble. UINT64_MAX means no redraw.
uint64_t ink_wave(void *session, const float *mono16k, uintptr_t count);
void ink_push(void *session, const float *mono16k, uintptr_t count);
// Consumes the session. Return value must be freed with ink_free.
char *ink_stop(void *session, bool cancel);
void ink_free(char *text);
