// Run through the exact FFI the desktop adapters use. Test audio: 16 kHz float32 LE.
#include "../ink.h"
#include <stdio.h>
int main(int argc, char **argv) {
  if (argc != 4 || !ink_load(argv[1], argv[2])) return 1;
  FILE *f = fopen(argv[3], "rb");
  void *session = ink_start();
  if (!f || !session) return 2;
  float x[320];
  size_t n;
  while ((n = fread(x, sizeof(float), 320, f))) ink_push(session, x, n);
  char *result = ink_stop(session, ferror(f));
  fclose(f);
  if (!result || !*result) return 3;
  puts(result);
  ink_free(result);
  return 0;
}
