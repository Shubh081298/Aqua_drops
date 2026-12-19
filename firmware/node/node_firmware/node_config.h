// ═══════════════════════════════════════════════════════════════════
//  Aqua Drops Tank Node — PINS AND TIMING (edit here only)
//  Board: ESP8266-12E (bare module, NodeMCU or Wemos D1 mini)
//  Arduino IDE: Tools → Board → "NodeMCU 1.0 (ESP-12E Module)" or
//               "Generic ESP8266 Module", Flash 4MB.
// ═══════════════════════════════════════════════════════════════════
#pragma once

#define NODE_FW_VERSION    "1.1.0"
#define NODE_FW_BYTE       11          // sent in DISCOVERY: major*10 + minor

// ── ESP8266 pins ─────────────────────────────────────────────────
//  NodeMCU labels in brackets.
#define I2C_SDA_PIN        4           // [D2] → PCF8574 SDA
#define I2C_SCL_PIN        5           // [D1] → PCF8574 SCL
#define LORA_NSS_PIN       15          // [D8] → RFM95W NSS   (SCK 14 [D5], MISO 12 [D6], MOSI 13 [D7])
#define LORA_RST_PIN       -1          // RFM95W RST not connected (module has its own pull-up)
#define LORA_DIO0_PIN      -1          // not connected: the radio is polled
#define LED_PIN            2           // [D4] onboard blue LED, active LOW
//  Battery mode only: wire GPIO16 [D0] → RST so the ESP8266 can wake from deep sleep.

// ── PCF8574 inputs (P0..P7). Every input switches to GND. ────────
#define PCF_FLOAT1_BIT     0           // P0  float 1 — bottom
#define PCF_FLOAT2_BIT     1           // P1  float 2
#define PCF_FLOAT3_BIT     2           // P2  float 3
#define PCF_FLOAT4_BIT     3           // P3  float 4 — top
#define PCF_INLET_BIT      4           // P4  SS-316 inlet probe (2nd probe pin → GND)
#define PCF_BUTTON_BIT     5           // P5  reset/pair button → GND
#define PCF_BATTERY_BIT    6           // P6  jumper to GND = BATTERY mode (deep sleep)
                                       // P7  spare
#define FLOAT_WET_LOW      true        // float closed (pin → GND) when water lifts it
#define INLET_WET_LOW      true        // water between the probe pins pulls P4 to GND

// ── LoRa (must match the hub) ────────────────────────────────────
#define LORA_FREQ_HZ       866E6
#define LORA_SF            7
#define LORA_BW_HZ         125E3
#define LORA_SYNC_WORD     0xA5
#define LORA_TX_POWER_DBM  17

// ── Timing ───────────────────────────────────────────────────────
#define DISCOVERY_MS       3000UL      // unpaired: DISCOVERY every 3 s (+ random 0..500 ms)
#define DATA_INTERVAL_MS   10000UL     // mains: DATA every 10 s, and at once on any change
#define FLOAT_DEBOUNCE_MS  2000UL      // mains: floats must hold 2 s (waves, splashes)
#define INLET_DEBOUNCE_MS  1000UL      // mains: inlet must hold 1 s
#define ACK_WAIT_MS        500UL       // wait for the hub's DATA_ACK
#define DATA_TRIES         3           // send attempts when no ACK
#define WIPE_HOLD_MS       10000UL     // hold the button 10 s → forget hub, back to new-node mode

// ── Battery mode (PCF8574 P6 jumper to GND) ─────────────────────
#define BAT_IDLE_S         20          // motor off: wake + report every 20 s (hub marks data stale at 60 s)
                                       // motor ON (hub ACK): stay AWAKE like mains until the hub says OFF
#define BAT_NOACK_SLEEP    3           // awake for the motor, but 3 reports in a row without ACK → back to sleep
#define BAT_UNPAIRED_FIRST_MS (15UL * 60UL * 1000UL)  // after power-on: stay awake 15 min to be found
#define BAT_UNPAIRED_WAKE_MS  30000UL  // later wakes while unpaired: awake 30 s ...
#define BAT_UNPAIRED_SLEEP_S  30       //   ... then sleep 30 s
