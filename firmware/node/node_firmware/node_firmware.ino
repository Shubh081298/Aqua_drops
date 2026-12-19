// ═══════════════════════════════════════════════════════════════════
//  Aqua Drops TANK NODE  —  ESP8266-12E + RFM95W (LoRa) + PCF8574
//
//  Reads 4 tank float switches + 1 SS-316 inlet probe through a PCF8574
//  and reports them to the hub over LoRa (packet layout: lora_protocol.h).
//  No Wi-Fi: only the hub talks to the cloud.
//
//  New node    : sends DISCOVERY every 3 s. Owner taps "Node search" in the app,
//                adds the node → hub sends PAIR_CMD → node stores that hub and
//                answers PAIR_ACK. From then on it belongs to that hub only:
//                PAIR_CMD from any other hub is ignored.
//  Paired      : sends DATA every 10 s and at once on any change (mains), or
//                wakes every 20 s, reports and deep-sleeps (battery). Hub answers
//                DATA_ACK with a motor-ON bit: while the motor runs a battery
//                node stays AWAKE and reports like a mains node (instant on any
//                change), then goes back to sleeping when the hub says OFF.
//  Reset       : hold the button (PCF8574 P5) 10 s → forgets the hub, restarts
//                as a new node. Battery mode: keep holding until the LED blinks
//                fast (up to ~30 s, the node checks the button when it wakes).
//  Power mode  : PCF8574 P6 open = MAINS (always on). P6 to GND = BATTERY
//                (deep sleep; GPIO16 must be wired to RST).
//
//  Serial 115200: STATUS, SEND, WIPE, HELP.
// ═══════════════════════════════════════════════════════════════════
#include <ESP8266WiFi.h>
#include <Wire.h>
#include <SPI.h>
#include <LoRa.h>
#include <EEPROM.h>
extern "C" {
#include <user_interface.h>
}
#include "node_config.h"
#include "lora_protocol.h"

// ── Pairing, kept in flash (EEPROM emulation) ─────────────────────
struct Pairing {
  uint32_t magic;
  uint32_t hubId;
  uint8_t  addr;
  uint8_t  check;
};
#define PAIR_MAGIC 0xAD0D0001UL

// ── Kept in RTC memory across deep sleep (battery mode) ───────────
struct RtcState {
  uint32_t magic;
  uint8_t  seq;
  uint8_t  motorOn;     // from the last DATA_ACK (bit0): 1 = stay awake (battery)
  uint8_t  noAck;       // DATA without an ACK in a row
  uint8_t  pad;
};
#define RTC_MAGIC 0xAD0D5EEDUL

struct Reading {
  uint8_t level;        // 0..4 wet floats, counted from the bottom
  bool    inlet;        // water at the inlet probe
  bool    fault;        // impossible float pattern or PCF8574 missing
  bool    button;
  bool    battery;      // P6 jumper
};

static uint32_t g_nodeId  = 0;
static uint32_t g_hubId   = 0;
static uint8_t  g_addr    = 0;
static bool     g_paired  = false;
static bool     g_battery = false;
static bool     g_loraOk  = false;
static int      g_pcfAddr = -1;
static RtcState g_rtc;
static int      g_lastAckFlags = -1;

// mains: debounced state actually reported
static Reading       g_sent;
static bool          g_haveSent = false;
static unsigned long g_lastData = 0;
static uint8_t       g_candLevel = 0xFF; static bool g_candFault = false;
static unsigned long g_candLevelSince = 0;
static int           g_candInlet = -1;   static unsigned long g_candInletSince = 0;
static uint8_t       g_stLevel = 0;  static bool g_stFault = false;  static bool g_stInlet = false;

// ═══════════════════════════════════════════════════════════════════
//  LED
// ═══════════════════════════════════════════════════════════════════
static void led(bool on) { digitalWrite(LED_PIN, on ? LOW : HIGH); }
static void ledBlink(int times, int ms) {
  for (int i = 0; i < times; i++) { led(true); delay(ms); led(false); delay(ms); }
}

// ═══════════════════════════════════════════════════════════════════
//  PCF8574
// ═══════════════════════════════════════════════════════════════════
static bool pcfFind() {
  const uint8_t base[2] = { 0x20, 0x38 };          // PCF8574 / PCF8574A
  for (int k = 0; k < 2; k++)
    for (uint8_t a = base[k]; a < base[k] + 8; a++) {
      Wire.beginTransmission(a);
      if (Wire.endTransmission() == 0) {
        g_pcfAddr = a;
        Wire.beginTransmission(a); Wire.write(0xFF); Wire.endTransmission();   // all pins = input (weak high)
        return true;
      }
    }
  g_pcfAddr = -1;
  return false;
}

static int pcfRaw() {
  if (g_pcfAddr < 0 && !pcfFind()) return -1;
  if (Wire.requestFrom((uint8_t)g_pcfAddr, (uint8_t)1) != 1) { g_pcfAddr = -1; return -1; }
  return Wire.read();
}

// Three reads 15 ms apart, bit-wise majority (filters a single glitch).
static int pcfStable() {
  int a = pcfRaw(); delay(15);
  int b = pcfRaw(); delay(15);
  int c = pcfRaw();
  if (a < 0 || b < 0 || c < 0) return -1;
  return (a & b) | (a & c) | (b & c);
}

static bool bitLow(int raw, int bit) { return !(raw & (1 << bit)); }

static Reading decode(int raw) {
  Reading r = { 0, false, true, false, false };
  if (raw < 0) return r;                           // PCF8574 missing → fault
  const int fb[4] = { PCF_FLOAT1_BIT, PCF_FLOAT2_BIT, PCF_FLOAT3_BIT, PCF_FLOAT4_BIT };
  bool wet[4];
  for (int i = 0; i < 4; i++) wet[i] = bitLow(raw, fb[i]) == FLOAT_WET_LOW;
  int lvl = 0;
  while (lvl < 4 && wet[lvl]) lvl++;               // contiguous from the bottom
  bool impossible = false;
  for (int i = lvl; i < 4; i++) if (wet[i]) impossible = true;   // upper float wet, lower dry
  r.level   = lvl;
  r.fault   = impossible;
  r.inlet   = bitLow(raw, PCF_INLET_BIT) == INLET_WET_LOW;
  r.button  = bitLow(raw, PCF_BUTTON_BIT);
  r.battery = bitLow(raw, PCF_BATTERY_BIT);
  return r;
}

// ═══════════════════════════════════════════════════════════════════
//  Pairing storage
// ═══════════════════════════════════════════════════════════════════
static uint8_t pairCheck(const Pairing& p) {
  return pktXor((const uint8_t*)&p, offsetof(Pairing, check)) ^ 0x5A;
}

static void loadPairing() {
  Pairing p; EEPROM.get(0, p);
  g_paired = p.magic == PAIR_MAGIC && p.check == pairCheck(p) && p.hubId != 0;
  g_hubId  = g_paired ? p.hubId : 0;
  g_addr   = g_paired ? p.addr  : 0;
}

static void savePairing(uint32_t hub, uint8_t addr) {
  Pairing p = { PAIR_MAGIC, hub, addr, 0 };
  p.check = pairCheck(p);
  EEPROM.put(0, p); EEPROM.commit();
  g_paired = true; g_hubId = hub; g_addr = addr;
}

static void wipeAndRestart() {
  Serial.println(F("[Node] ✓ Pairing erased — restarting as a NEW node"));
  Pairing p; memset(&p, 0xFF, sizeof(p));
  EEPROM.put(0, p); EEPROM.commit();
  g_rtc.magic = 0; ESP.rtcUserMemoryWrite(0, (uint32_t*)&g_rtc, sizeof(g_rtc));
  ledBlink(20, 50);
  ESP.restart();
}

// ═══════════════════════════════════════════════════════════════════
//  LoRa
// ═══════════════════════════════════════════════════════════════════
static void loraBegin() {
  LoRa.setPins(LORA_NSS_PIN, LORA_RST_PIN, LORA_DIO0_PIN);
  if (!LoRa.begin(LORA_FREQ_HZ)) {
    Serial.println(F("[LoRa] ✗ RFM95W not found — check wiring"));
    return;
  }
  LoRa.setSpreadingFactor(LORA_SF);
  LoRa.setSignalBandwidth(LORA_BW_HZ);
  LoRa.setCodingRate4(5);
  LoRa.setSyncWord(LORA_SYNC_WORD);
  LoRa.setTxPower(LORA_TX_POWER_DBM);
  LoRa.enableCrc();
  g_loraOk = true;
}

static void loraSend(const uint8_t* b, int n) {
  if (!g_loraOk) return;
  led(true);
  LoRa.beginPacket(); LoRa.write(b, n); LoRa.endPacket();
  led(false);
}

static void sendPairAck() {
  uint8_t b[PKT_LEN_PAIR_ACK];
  b[0] = PKT_PAIR_ACK;
  pktPut32(b + 1, g_nodeId);
  pktPut32(b + 5, g_hubId);
  b[9] = pktXor(b, 9);
  loraSend(b, sizeof(b));
}

static void sendDiscovery() {
  uint8_t b[PKT_LEN_DISCOVERY];
  b[0] = PKT_DISCOVERY;
  pktPut32(b + 1, g_nodeId);
  b[5] = NODE_FW_BYTE;
  b[6] = pktXor(b, 6);
  loraSend(b, sizeof(b));
}

// Handle one received packet. Returns the DATA_ACK flags if it was our ACK
// for `seq`, else -1.
static int handlePacket(int wantSeq) {
  if (!g_loraOk) return -1;
  int sz = LoRa.parsePacket();
  if (sz <= 0) return -1;
  uint8_t b[32]; int n = 0;
  while (LoRa.available() && n < (int)sizeof(b)) b[n++] = LoRa.read();
  while (LoRa.available()) LoRa.read();
  if (n < 2 || pktXor(b, n - 1) != b[n - 1]) return -1;
  if (pktGet32(b + 1) != g_nodeId) return -1;      // not for us

  if (b[0] == PKT_PAIR_CMD && n == PKT_LEN_PAIR_CMD) {
    uint32_t hub = pktGet32(b + 5);
    if (!g_paired) {
      savePairing(hub, b[9]);
      Serial.printf("[Node] ✓ Paired with hub %08X — locked to this hub\n", (unsigned)hub);
      sendPairAck();
      g_haveSent = false;                          // send fresh DATA soon
    } else if (hub == g_hubId) {
      sendPairAck();                               // hub missed our ACK — answer again
    } else {
      Serial.printf("[Node] Ignored PAIR_CMD from hub %08X (locked to %08X)\n", (unsigned)hub, (unsigned)g_hubId);
    }
    return -1;
  }
  if (b[0] == PKT_DATA_ACK && n == PKT_LEN_DATA_ACK && g_paired &&
      pktGet32(b + 5) == g_hubId && (wantSeq < 0 || b[9] == (uint8_t)wantSeq)) {
    return b[10];
  }
  return -1;
}

// Send DATA, wait for the hub's ACK, retry. Returns ACK flags or -1.
static int sendData(const Reading& r) {
  g_rtc.seq++;
  uint8_t b[PKT_LEN_DATA];
  b[0] = PKT_DATA;
  pktPut32(b + 1, g_nodeId);
  pktPut32(b + 5, g_hubId);
  b[9]  = g_rtc.seq;
  b[10] = r.level;
  b[11] = (r.inlet ? DATA_FLAG_INLET1 : 0) | (r.fault ? DATA_FLAG_FAULT : 0);
  b[12] = pktXor(b, 12);
  for (int t = 0; t < DATA_TRIES; t++) {
    loraSend(b, sizeof(b));
    unsigned long t0 = millis();
    while (millis() - t0 < ACK_WAIT_MS) {
      int f = handlePacket(b[9]);
      if (f >= 0) {
        g_rtc.noAck = 0;
        g_lastAckFlags = f;
        g_rtc.motorOn = (f & ACK_FLAG_MOTOR_ON) ? 1 : 0;
        Serial.printf("[Node] → DATA level %d/4 inlet %s%s  ✓ ACK%s\n", r.level, r.inlet ? "WET" : "dry",
                      r.fault ? " FAULT" : "", (f & ACK_FLAG_MOTOR_ON) ? " (motor ON)" : "");
        return f;
      }
      delay(2);
      yield();
    }
    delay(random(200, 700));                       // back off before the retry
  }
  if (g_rtc.noAck < 255) g_rtc.noAck++;
  if (g_rtc.noAck >= BAT_NOACK_SLEEP) g_rtc.motorOn = 0;    // hub silent → don't keep the battery awake
  Serial.printf("[Node] → DATA level %d/4 inlet %s%s  ✗ no ACK (%d in a row)\n", r.level,
                r.inlet ? "WET" : "dry", r.fault ? " FAULT" : "", g_rtc.noAck);
  return -1;
}

// ═══════════════════════════════════════════════════════════════════
//  Button: hold WIPE_HOLD_MS → wipe. Blocks only while held.
// ═══════════════════════════════════════════════════════════════════
static void checkButtonHold() {
  int raw = pcfRaw();
  if (raw < 0 || !bitLow(raw, PCF_BUTTON_BIT)) return;
  Serial.println(F("[Node] Button held — keep holding 10 s to erase pairing"));
  unsigned long t0 = millis();
  while (true) {
    raw = pcfRaw();
    if (raw < 0 || !bitLow(raw, PCF_BUTTON_BIT)) { led(false); Serial.println(F("[Node] Button released")); return; }
    unsigned long held = millis() - t0;
    led((held / 250) % 2);                         // slow blink while counting
    if (held >= WIPE_HOLD_MS) wipeAndRestart();
    delay(20);
    yield();
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Serial
// ═══════════════════════════════════════════════════════════════════
static void printStatus() {
  int raw = pcfRaw();
  Reading r = decode(raw);
  Serial.println(F("\n──────── NODE STATUS ────────"));
  Serial.printf("  Node ID : %08X  fw %s  mode %s\n", (unsigned)g_nodeId, NODE_FW_VERSION, g_battery ? "BATTERY" : "MAINS");
  Serial.printf("  Paired  : %s", g_paired ? "YES" : "no (sending DISCOVERY)");
  if (g_paired) Serial.printf("  hub %08X", (unsigned)g_hubId);
  Serial.println();
  Serial.printf("  LoRa    : %s   PCF8574: %s", g_loraOk ? "OK" : "NOT FOUND", g_pcfAddr >= 0 ? "OK" : "NOT FOUND");
  if (g_pcfAddr >= 0) Serial.printf(" (0x%02X, raw 0x%02X)", g_pcfAddr, raw);
  Serial.println();
  Serial.printf("  Tank    : %d/4 floats wet%s   inlet %s   button %s\n", r.level, r.fault ? " FAULT" : "",
                r.inlet ? "WET" : "dry", r.button ? "pressed" : "-");
  Serial.printf("  Last ACK: %s%s\n", g_lastAckFlags < 0 ? "-" : (g_lastAckFlags & ACK_FLAG_MOTOR_ON) ? "motor ON" : "motor off",
                g_battery && g_rtc.motorOn ? "  (battery: awake while motor runs)" : "");
}

static void handleSerial() {
  static String line;
  while (Serial.available()) {
    char ch = Serial.read();
    if (ch == '\r') continue;
    if (ch != '\n') { if (line.length() < 40) line += ch; continue; }
    line.trim(); line.toUpperCase();
    if (line == "STATUS")     printStatus();
    else if (line == "SEND")  { g_haveSent = false; Serial.println(F("[Node] DATA on next loop")); }
    else if (line == "WIPE")  wipeAndRestart();
    else if (line.length())   Serial.println(F("Commands: STATUS, SEND, WIPE"));
    line = "";
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Battery mode: one wake cycle, then deep sleep
// ═══════════════════════════════════════════════════════════════════
static void deepSleepFor(uint32_t sec) {
  Serial.printf("[Node] Sleep %u s\n", (unsigned)sec);
  ESP.rtcUserMemoryWrite(0, (uint32_t*)&g_rtc, sizeof(g_rtc));
  if (g_loraOk) LoRa.sleep();
  led(false);
  Serial.flush();
  ESP.deepSleep((uint64_t)sec * 1000000ULL, WAKE_RF_DISABLED);
  delay(100);
}

static void batteryCycle(bool coldBoot) {
  checkButtonHold();
  if (g_paired) {
    Reading r = decode(pcfStable());
    sendData(r);
    if (g_rtc.motorOn) {                           // motor running → stay awake, loop() reports instantly
      Serial.println(F("[Node] Motor ON → staying awake until the hub says OFF"));
      g_stLevel = r.level; g_stFault = r.fault; g_stInlet = r.inlet;
      g_candLevel = r.level; g_candFault = r.fault; g_candInlet = r.inlet;
      g_candLevelSince = g_candInletSince = millis();
      g_sent = r; g_haveSent = true; g_lastData = millis();
      return;
    }
    deepSleepFor(BAT_IDLE_S);
    return;
  }
  // unpaired: stay awake long enough to be found by "Node search"
  unsigned long awake = coldBoot ? BAT_UNPAIRED_FIRST_MS : BAT_UNPAIRED_WAKE_MS;
  Serial.printf("[Node] Not paired — discovery for %lu s\n", awake / 1000UL);
  unsigned long t0 = millis(), lastDisc = 0, gap = 0;
  while (millis() - t0 < awake && !g_paired) {
    if (millis() - lastDisc >= gap) { sendDiscovery(); lastDisc = millis(); gap = DISCOVERY_MS + random(0, 500); }
    handlePacket(-1);
    checkButtonHold();
    handleSerial();
    delay(5);
    yield();
  }
  if (g_paired) {                                  // just paired: report right away
    Reading r = decode(pcfStable());
    sendData(r);
    deepSleepFor(BAT_IDLE_S);
  } else {
    deepSleepFor(BAT_UNPAIRED_SLEEP_S);
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Setup / loop
// ═══════════════════════════════════════════════════════════════════
void setup() {
  pinMode(LED_PIN, OUTPUT); led(false);
  WiFi.mode(WIFI_OFF); WiFi.forceSleepBegin(); delay(1);    // radio off: LoRa only
  Serial.begin(115200);
  delay(20);

  uint8_t mac[6]; wifi_get_macaddr(STATION_IF, mac);
  g_nodeId = ((uint32_t)mac[2] << 24) | ((uint32_t)mac[3] << 16) | ((uint32_t)mac[4] << 8) | mac[5];
  randomSeed(g_nodeId ^ micros());

  EEPROM.begin(sizeof(Pairing));
  loadPairing();

  bool coldBoot = ESP.getResetInfoPtr()->reason != REASON_DEEP_SLEEP_AWAKE;
  ESP.rtcUserMemoryRead(0, (uint32_t*)&g_rtc, sizeof(g_rtc));
  if (coldBoot || g_rtc.magic != RTC_MAGIC) { memset(&g_rtc, 0, sizeof(g_rtc)); g_rtc.magic = RTC_MAGIC; }

  Wire.begin(I2C_SDA_PIN, I2C_SCL_PIN);
  bool pcf = pcfFind();
  int raw = pcf ? pcfRaw() : -1;
  g_battery = raw >= 0 && bitLow(raw, PCF_BATTERY_BIT);
  loraBegin();

  if (coldBoot) {
    Serial.printf("\n\n[Node] Aqua Drops tank node v%s  ID %08X  %s\n", NODE_FW_VERSION, (unsigned)g_nodeId,
                  g_battery ? "BATTERY mode (GPIO16→RST needed)" : "MAINS mode");
    Serial.printf("[Node] PCF8574 %s, LoRa %s, %s\n", pcf ? "OK" : "NOT FOUND (level = fault)",
                  g_loraOk ? "OK" : "NOT FOUND",
                  g_paired ? ("paired to hub " + String(g_hubId, HEX)).c_str() : "NOT paired — discovery");
    ledBlink(2, 100);
  }
  if (g_battery) batteryCycle(coldBoot);           // ends in deep sleep
}

void loop() {                                      // MAINS mode, or BATTERY while the motor runs
  unsigned long now = millis();
  handleSerial();
  handlePacket(-1);                                // PAIR_CMD, stray ACKs
  checkButtonHold();

  if (!g_paired) {
    static unsigned long lastDisc = 0, gap = 0, lastBlink = 0;
    if (now - lastDisc >= gap) { sendDiscovery(); lastDisc = now; gap = DISCOVERY_MS + random(0, 500); }
    if (now - lastBlink >= 1000) { lastBlink = now; led(true); delay(30); led(false); }   // 1 Hz = waiting to pair
    delay(5);
    return;
  }

  // debounce: floats 2 s, inlet 1 s
  Reading r = decode(pcfRaw());
  if (r.level != g_candLevel || r.fault != g_candFault) { g_candLevel = r.level; g_candFault = r.fault; g_candLevelSince = now; }
  if ((int)r.inlet != g_candInlet) { g_candInlet = r.inlet; g_candInletSince = now; }
  bool changed = false;
  if (now - g_candLevelSince >= FLOAT_DEBOUNCE_MS && (g_candLevel != g_stLevel || g_candFault != g_stFault)) {
    g_stLevel = g_candLevel; g_stFault = g_candFault; changed = true;
  }
  if (now - g_candInletSince >= INLET_DEBOUNCE_MS && (bool)g_candInlet != g_stInlet) {
    g_stInlet = g_candInlet; changed = true;
  }

  if (!g_haveSent || changed || now - g_lastData >= DATA_INTERVAL_MS) {
    if (!g_haveSent) {                             // first report after boot/pairing: use the raw reading
      g_stLevel = r.level; g_stFault = r.fault; g_stInlet = r.inlet;
    }
    Reading s = { g_stLevel, g_stInlet, g_stFault, false, false };
    sendData(s);
    g_sent = s; g_haveSent = true;
    g_lastData = millis();
    if (g_battery && !g_rtc.motorOn) {             // hub says motor OFF (or silent) → back to sleeping
      Serial.println(F("[Node] Motor OFF → back to deep sleep"));
      deepSleepFor(BAT_IDLE_S);
    }
  }
  delay(20);
}
