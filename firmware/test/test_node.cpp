// PC tests for the tank node float decoding and the DATA flags byte.
// Runs the real firmware/node/node_firmware/float_logic.h over all 256 PCF8574 patterns.
#include <cstdio>
#include <cstdint>
#include "../node/node_firmware/node_config.h"
#include "../node/node_firmware/lora_protocol.h"
#include "../node/node_firmware/float_logic.h"

static int pass = 0, fail = 0;
#define CHECK(c, ...) do { if (c) pass++; else { fail++; printf("  FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)

int main() {
  printf("Aqua Drops node logic tests (%s)\n", NODE_FW_VERSION);
  for (int raw = 0; raw < 256; raw++) {
    Reading r = decode(raw);
    // expected, written independently: P0..P3 floats (LOW = wet), P4 inlet (LOW = wet)
    bool wet[4]; uint8_t m = 0;
    for (int i = 0; i < 4; i++) { wet[i] = !(raw & (1 << i)); if (wet[i]) m |= 1 << i; }
    int lvl = 0; while (lvl < 4 && wet[lvl]) lvl++;
    bool fault = (m >> lvl) != 0;
    bool inlet = !(raw & 0x10);
    CHECK(r.level == lvl, "raw %02X level %d != %d", raw, r.level, lvl);
    CHECK(r.fault == fault, "raw %02X fault", raw);
    CHECK(r.mask == m && r.maskValid, "raw %02X mask", raw);
    CHECK(r.inlet == inlet, "raw %02X inlet", raw);
    CHECK(r.battery == !(raw & 0x40), "raw %02X battery jumper", raw);
    CHECK(r.button == !(raw & 0x20), "raw %02X button", raw);

    uint8_t f = dataFlags(r);
    CHECK(((f >> DATA_FLOAT_SHIFT) & 0x0F) == m, "raw %02X flags mask", raw);
    CHECK(f & DATA_FLAG_MASK_VALID, "raw %02X mask-valid bit", raw);
    CHECK(!!(f & DATA_FLAG_FAULT) == fault, "raw %02X fault bit", raw);
    CHECK(!!(f & DATA_FLAG_INLET1) == inlet, "raw %02X inlet bit", raw);
    CHECK(!(f & DATA_FLAG_INLET2), "raw %02X inlet2 stays 0", raw);
    // a 2.4.x hub reads only bits 0..2: same meaning as node 1.1.0
    uint8_t old = (inlet ? DATA_FLAG_INLET1 : 0) | (fault ? DATA_FLAG_FAULT : 0);
    CHECK((f & 0x07) == old, "raw %02X backward compatible bits 0..2", raw);
  }
  // examples a person can check by eye
  Reading full = decode(0xF0);          // all 4 floats wet, inlet dry (P4 high)
  CHECK(full.level == 4 && !full.fault, "all floats wet → level 4");
  Reading stuck = decode(0xF0 | 0x04);  // float 3 dry (stuck), 1,2,4 wet
  CHECK(stuck.level == 2 && stuck.fault && stuck.mask == 0x0B, "float 3 stuck dry → level 2 + fault + mask 1011");
  Reading none = decode(-1);            // PCF8574 not answering
  CHECK(none.fault && !none.maskValid && !(dataFlags(none) & DATA_FLAG_MASK_VALID), "PCF8574 missing → fault, no mask");
  CHECK(PKT_LEN_DATA == 13, "DATA packet still 13 bytes");

  printf("%d checks passed, %d failed\n", pass, fail);
  return fail ? 1 : 0;
}
