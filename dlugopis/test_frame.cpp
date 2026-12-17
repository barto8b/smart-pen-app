// Test na komputerze: g++ -I smart_pen test_frame.cpp -o /tmp/t && /tmp/t
#include <assert.h>
#include <stdio.h>
#include "frame.h"

int main() {
  uint8_t f[4 + 3];
  putLength(f, 3);
  f[4] = 'a'; f[5] = 'b'; f[6] = 'c';
  FrameReader r;
  assert(!r.feed(f, 2));      // ramka pocięta na kawałki
  assert(!r.feed(f + 2, 4));
  assert(r.feed(f + 6, 1));
  assert(r.feed(f, 7));       // druga ramka w jednym kawałku
  uint8_t bad[4] = {0, 0, 0, 0};
  assert(!r.feed(bad, 4));    // zerowa długość jest odrzucana
  assert(r.feed(f, 7));       // i parser dalej działa
  puts("ok");
}
