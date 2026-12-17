#pragma once
#include <stddef.h>
#include <stdint.h>

// Ramka jak w aplikacji (App/FrameAssembler.swift): 4 bajty długości little-endian + treść.
static const uint32_t kMaxFrame = 2000000;

inline void putLength(uint8_t out[4], uint32_t n) {
  for (int i = 0; i < 4; i++) out[i] = (n >> (8 * i)) & 0xFF;
}

// Składa ramki odpowiedzi z kawałków BLE. Treść pomijamy: długopis potrzebuje tylko
// sygnału "odpowiedź dotarła" (tekst czyta telefon).
struct FrameReader {
  uint8_t hdr[4];
  size_t hdrGot = 0;
  uint32_t len = 0, got = 0;

  // true, gdy w tym kawałku skończyła się co najmniej jedna ramka.
  bool feed(const uint8_t* d, size_t n) {
    bool done = false;
    for (size_t i = 0; i < n; i++) {
      if (hdrGot < 4) {
        hdr[hdrGot++] = d[i];
        if (hdrGot == 4) {
          len = hdr[0] | hdr[1] << 8 | hdr[2] << 16 | (uint32_t)hdr[3] << 24;
          got = 0;
          if (len == 0 || len > kMaxFrame) hdrGot = 0;  // błędna długość: czekamy na nową ramkę
        }
      } else if (++got == len) {
        hdrGot = 0;
        done = true;
      }
    }
    return done;
  }
};
