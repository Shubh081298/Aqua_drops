// ═══════════════════════════════════════════════════════════════════
//  Tank node — float / inlet decoding and the DATA flags byte.
//  Pure logic (no hardware), shared by node_firmware.ino and the PC tests
//  (firmware/test/test_node.cpp). Needs node_config.h + lora_protocol.h first.
// ═══════════════════════════════════════════════════════════════════
#pragma once
#include <stdint.h>

struct Reading {
  uint8_t level;        // 0..4 wet floats, counted from the bottom
  bool    inlet;        // water at the inlet probe
  bool    fault;        // impossible float pattern or PCF8574 missing
  bool    button;
  bool    battery;      // P6 jumper
  uint8_t mask;         // which floats are wet: bit0 = float 1 (bottom) … bit3 = float 4 (top)
  bool    maskValid;    // false when the PCF8574 could not be read
};

static inline bool bitLow(int raw, int bit) { return !(raw & (1 << bit)); }

// raw = PCF8574 port byte, or -1 when the chip did not answer (→ fault, no mask).
static inline Reading decode(int raw) {
  Reading r = { 0, false, true, false, false, 0, false };
  if (raw < 0) return r;
  const int fb[4] = { PCF_FLOAT1_BIT, PCF_FLOAT2_BIT, PCF_FLOAT3_BIT, PCF_FLOAT4_BIT };
  bool wet[4];
  uint8_t m = 0;
  for (int i = 0; i < 4; i++) {
    wet[i] = bitLow(raw, fb[i]) == FLOAT_WET_LOW;
    if (wet[i]) m |= 1 << i;
  }
  int lvl = 0;
  while (lvl < 4 && wet[lvl]) lvl++;               // contiguous from the bottom
  bool impossible = false;
  for (int i = lvl; i < 4; i++) if (wet[i]) impossible = true;   // upper float wet, lower dry
  r.level     = lvl;
  r.fault     = impossible;
  r.inlet     = bitLow(raw, PCF_INLET_BIT) == INLET_WET_LOW;
  r.button    = bitLow(raw, PCF_BUTTON_BIT);
  r.battery   = bitLow(raw, PCF_BATTERY_BIT);
  r.mask      = m;
  r.maskValid = true;
  return r;
}

// DATA packet byte [11] (lora_protocol.h).
static inline uint8_t dataFlags(const Reading& r) {
  uint8_t f = (r.inlet ? DATA_FLAG_INLET1 : 0) | (r.fault ? DATA_FLAG_FAULT : 0);
  if (r.maskValid) f |= DATA_FLAG_MASK_VALID | (uint8_t)((r.mask & 0x0F) << DATA_FLOAT_SHIFT);
  return f;
}
