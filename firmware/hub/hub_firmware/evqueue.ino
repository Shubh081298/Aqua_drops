// ═══════════════════════════════════════════════════════════════════
//  OFFLINE EVENT QUEUE IN FLASH (LittleFS on the "spiffs" partition)
//
//  control task ──pushEvent()──► RAM ring (64) ──evqPersist()──► flash file
//                                               (Arduino loop, every pass,
//                                                online or offline)
//  flash file ──drainEvents()──► Firestore, oldest first, when online.
//
//  • Survives power cuts and reboots. Fixed-size slots in one file used as a
//    ring; slot = seq % N. Every record has a CRC, so a write cut by a power
//    loss is skipped, never uploaded as garbage.
//  • "ev_done" (NVS) = last uploaded seq. Queue full → the oldest NOT yet
//    uploaded events are dropped (logged).
//  • Time: events recorded before NTP has synced get the real time later if
//    this boot syncs (boot offset table in NVS). If the hub restarted before
//    ever getting the time, the event is uploaded with a best guess
//    (last known time + uptime) and "timeApprox": true.
//  • Minimal SPIFFS partition (128 KB) → ~750 events ≈ a week+ offline.
//    No usable partition → falls back to the RAM ring (old behaviour).
// ═══════════════════════════════════════════════════════════════════
#include <LittleFS.h>

#define EVQ_FILE   "/evq.bin"
#define EVQ_MAGIC  0xE7A4   // 2.7.0: record grew (waterArrivalS, fillS); 0xE7A3 = 2.6.2; 0xE7A2 = 2.6.0

bool            g_evqOk   = false;
static uint32_t g_evqN    = 0;       // slots in the file
static uint32_t g_evqNext = 1;       // seq of the next event
static uint32_t g_evqDone = 0;       // last uploaded seq
static uint16_t g_boot    = 0;
static uint32_t g_lastEpBoot = 0;    // last known UTC time before this boot (NVS)

struct BootOff { uint16_t boot; uint32_t off; };   // epoch at millis() = 0 for a boot
static BootOff  g_bootOff[16];

static uint16_t crc16(const uint8_t* d, size_t n) {
  uint16_t c = 0xFFFF;
  while (n--) { c ^= *d++; for (int i = 0; i < 8; i++) c = (c & 1) ? (c >> 1) ^ 0xA001 : c >> 1; }
  return c;
}
static uint16_t recCrc(const EvRec& r) { return crc16((const uint8_t*)&r, offsetof(EvRec, crc)); }

static bool readSlot(uint32_t slot, EvRec& r) {
  File f = LittleFS.open(EVQ_FILE, "r");
  if (!f) return false;
  bool ok = f.seek(slot * sizeof(EvRec)) && f.read((uint8_t*)&r, sizeof(r)) == sizeof(r);
  f.close();
  return ok && r.magic == EVQ_MAGIC && r.crc == recCrc(r);
}

static void saveDone() {
  Preferences p; p.begin(NVS_NAMESPACE, false); p.putUInt("ev_done", g_evqDone); p.end();
}

uint32_t evqPending() { return g_evqOk ? g_evqNext - 1 - g_evqDone : 0; }

void evqBegin() {
  Preferences p; p.begin(NVS_NAMESPACE, false);
  g_boot = p.getUShort("bootcnt", 0) + 1;
  p.putUShort("bootcnt", g_boot);
  g_evqDone    = p.getUInt("ev_done", 0);
  g_lastEpBoot = p.getUInt("last_ep", 0);
  memset(g_bootOff, 0, sizeof(g_bootOff));
  if (p.getBytesLength("bootoff") == sizeof(g_bootOff)) p.getBytes("bootoff", g_bootOff, sizeof(g_bootOff));
  p.end();

  if (!LittleFS.begin(true)) {                    // formats the partition the first time
    Serial.println(F("[Evq ] ✗ No flash file system — offline events kept in RAM only (lost on power cut)"));
    return;
  }
  size_t want = (size_t)LittleFS.totalBytes() * EVQ_FS_SHARE / 100;
  g_evqN = want / sizeof(EvRec);
  if (g_evqN < 32) { Serial.println(F("[Evq ] ✗ Flash partition too small — RAM only")); return; }
  size_t bytes = (size_t)g_evqN * sizeof(EvRec);

  File f = LittleFS.open(EVQ_FILE, "r");
  size_t have = f ? f.size() : 0;
  if (f) f.close();
  if (have != bytes) {                            // first run or size changed → fresh, empty file
    f = LittleFS.open(EVQ_FILE, "w");
    if (!f) { Serial.println(F("[Evq ] ✗ Cannot create queue file — RAM only")); return; }
    uint8_t zero[256]; memset(zero, 0, sizeof(zero));
    for (size_t w = 0; w < bytes; w += sizeof(zero)) f.write(zero, min(sizeof(zero), bytes - w));
    f.close();
    Serial.printf("[Evq ] New queue file: %u slots × %u B\n", (unsigned)g_evqN, (unsigned)sizeof(EvRec));
  }

  // find the newest record → next seq
  uint32_t maxSeq = 0;
  f = LittleFS.open(EVQ_FILE, "r");
  EvRec r;
  for (uint32_t s = 0; s < g_evqN; s++) {
    if (f.read((uint8_t*)&r, sizeof(r)) != sizeof(r)) break;
    if (r.magic == EVQ_MAGIC && r.crc == recCrc(r) && r.seq > maxSeq) maxSeq = r.seq;
    if ((s & 63) == 0 && esp_task_wdt_status(NULL) == ESP_OK) esp_task_wdt_reset();   // only once subscribed
  }
  f.close();
  g_evqNext = max(maxSeq, g_evqDone) + 1;
  if (g_evqNext - 1 - g_evqDone > g_evqN) { g_evqDone = g_evqNext - 1 - g_evqN; saveDone(); }
  g_evqOk = true;
  Serial.printf("[Evq ] ✓ Flash queue %u slots (~%u KB), %u event(s) waiting, boot #%u\n",
                (unsigned)g_evqN, (unsigned)(bytes / 1024), (unsigned)evqPending(), g_boot);
}

static void evqAppend(const HubEvent& e) {
  EvRec r; memset(&r, 0, sizeof(r));
  r.magic = EVQ_MAGIC; r.kind = e.kind; r.alert = e.alert;
  r.seq   = g_evqNext;
  r.ms    = e.ms; r.ms2 = e.ms2; r.boot = g_boot;
  if (e.epoch) r.epoch = (uint32_t)e.epoch;
  else if (timeSynced()) r.epoch = (uint32_t)(time(nullptr) - (time_t)((millis() - e.ms) / 1000UL));
  r.approx = r.epoch ? r.epoch : (g_lastEpBoot ? g_lastEpBoot + e.ms / 1000UL : 0);
  r.level = e.level; r.level2 = e.level2; r.amps = e.amps;
  r.runAvg = e.runAvg; r.runPeak = e.runPeak;
  r.nodeRssi = e.nodeRssi; r.nodeSnr = e.nodeSnr; r.nodeHeard = e.nodeHeard;
  r.waterArrivalS = e.waterArrivalS; r.fillS = e.fillS;
  r.inlet = e.inlet; r.motorSt = e.motorSt;
  memcpy(r.validity, e.validity, sizeof(r.validity));
  memcpy(r.text, e.text, sizeof(r.text));
  memcpy(r.text2, e.text2, sizeof(r.text2));
  r.crc = recCrc(r);

  File f = LittleFS.open(EVQ_FILE, "r+");
  bool ok = f && f.seek((r.seq % g_evqN) * sizeof(EvRec)) && f.write((const uint8_t*)&r, sizeof(r)) == sizeof(r);
  if (f) f.close();
  if (!ok) { Serial.println(F("[Evq ] ✗ flash write failed — event lost")); return; }
  g_evqNext++;
  if (g_evqNext - 1 - g_evqDone > g_evqN) {       // ring full → oldest not-yet-uploaded event overwritten
    g_evqDone = g_evqNext - 1 - g_evqN;
    saveDone();
    Serial.println(F("[Evq ] ⚠ Queue full — oldest offline event dropped"));
  }
}

// Arduino loop, every pass: RAM ring → flash. Works with or without network.
void evqPersist() {
  if (!g_evqOk) return;
  for (int i = 0; i < 8; i++) {
    LOCK();
    if (g_evCount == 0) { UNLOCK(); return; }
    HubEvent e = g_ev[g_evHead];
    g_evHead = (g_evHead + 1) % EVENT_RING;
    g_evCount--;
    UNLOCK();
    evqAppend(e);
  }
}

// Oldest event not yet uploaded. Skips records ruined by a power cut.
bool evqPeek(HubEvent& e, time_t& t, bool& approx) {
  while (g_evqOk && g_evqDone + 1 < g_evqNext) {
    uint32_t seq = g_evqDone + 1;
    EvRec r;
    if (readSlot(seq % g_evqN, r) && r.seq == seq) {
      memset(&e, 0, sizeof(e));
      e.kind = (EvKind)r.kind; e.alert = r.alert;
      e.ms = r.ms; e.ms2 = r.ms2;
      e.level = r.level; e.level2 = r.level2; e.amps = r.amps;
      e.runAvg = r.runAvg; e.runPeak = r.runPeak;
      e.nodeRssi = r.nodeRssi; e.nodeSnr = r.nodeSnr; e.nodeHeard = r.nodeHeard;
      e.waterArrivalS = r.waterArrivalS; e.fillS = r.fillS;
      e.inlet = r.inlet; e.motorSt = r.motorSt;
      memcpy(e.validity, r.validity, sizeof(e.validity)); e.validity[sizeof(e.validity) - 1] = 0;
      memcpy(e.text, r.text, sizeof(e.text));             e.text[sizeof(e.text) - 1] = 0;
      memcpy(e.text2, r.text2, sizeof(e.text2));          e.text2[sizeof(e.text2) - 1] = 0;
      approx = false;
      if (r.epoch) t = r.epoch;
      else {
        uint32_t off = 0;
        for (auto& b : g_bootOff) if (b.boot == r.boot && b.off) off = b.off;
        if (off) t = off + r.ms / 1000UL;                  // that boot got the time later → exact
        else { approx = true; t = r.approx > 1600000000UL ? r.approx : time(nullptr); }
      }
      return true;
    }
    Serial.printf("[Evq ] Skipped damaged event #%u\n", (unsigned)seq);
    g_evqDone = seq; saveDone();
  }
  return false;
}

void evqPop() { g_evqDone++; saveDone(); }

// Loop: remember when this boot got the real time, and the last known time.
void evqTimeTick() {
  static bool offSaved = false;
  static unsigned long tSave = 0;
  if (!timeSynced()) return;
  unsigned long now = millis();
  if (!offSaved) {
    offSaved = true;
    g_bootOff[g_boot % 16] = { g_boot, (uint32_t)(time(nullptr) - (time_t)(now / 1000UL)) };
    Preferences p; p.begin(NVS_NAMESPACE, false); p.putBytes("bootoff", g_bootOff, sizeof(g_bootOff)); p.end();
  }
  if (tSave == 0 || now - tSave >= HISTORY_INTERVAL_MS) {
    tSave = now;
    Preferences p; p.begin(NVS_NAMESPACE, false); p.putUInt("last_ep", (uint32_t)time(nullptr)); p.end();
  }
}
