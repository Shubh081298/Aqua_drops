// ═══════════════════════════════════════════════════════════════════
//  LINK CHECK (2.6.2) — 60 s radio test to the paired node, command link_test_start
//  Only OBSERVES: packet handling, ACKs and motor logic run exactly as before.
//  Hooks (control task, caller holds g_mx): linkTestPacket / linkTestBad / linkTestNoise
//  from lora_link.ino, linkTestTick from controlTick. The loop (cloud.ino) writes
//  devices/{id}/linkTest/current: state "running" at the start, "done" at the end.
// ═══════════════════════════════════════════════════════════════════

LinkTest g_link;

// Expected packets in a window: window / report interval, rounded.
int linkExpected(unsigned long windowMs, unsigned long intervalMs) {
  if (!intervalMs) return 0;
  return (int)((windowMs + intervalMs / 2) / intervalMs);
}

// Node report interval: mains nodes send every 10 s, battery nodes every 20 s, and the
// DATA packet does not say which. Smallest gap between two packets ≥ 15 s → battery.
unsigned long linkInterval(unsigned long minGapMs) {
  return (minGapMs >= LINK_BATTERY_GAP_MS) ? NODE_BATTERY_INTERVAL_MS : NODE_MAINS_INTERVAL_MS;
}

// Median of n values (n ≥ 1). Does not change the input.
int medianInt(const int16_t* v, int n) {
  int16_t t[LINK_NOISE_MAX];
  if (n > LINK_NOISE_MAX) n = LINK_NOISE_MAX;
  for (int i = 0; i < n; i++) t[i] = v[i];
  for (int i = 1; i < n; i++) {                    // insertion sort, n ≤ 64
    int16_t x = t[i]; int j = i - 1;
    while (j >= 0 && t[j] > x) { t[j + 1] = t[j]; j--; }
    t[j + 1] = x;
  }
  return (n % 2) ? t[n / 2] : (t[n / 2 - 1] + t[n / 2]) / 2;
}

// "" = started. Otherwise the reason it was refused.
String linkTestStart(unsigned long now) {
  if (!gs.nodePaired)            return "No tank node paired";
  if (gs.motor == M_REQUESTED)   return "Motor is starting, try again in a moment";
  if (gs.motor == M_STOPPING)    return "Motor is stopping, try again in a moment";
  if (g_link.active)             return "A link check is already running";
  g_link = LinkTest();
  g_link.active     = true;
  g_link.startMs    = now;
  g_link.startEpoch = epochNow();
  g_link.nodeId     = gs.nodeId;
  Serial.printf("[Link] Link check started (%lu s) for node %08X\n", LINK_TEST_MS / 1000, (unsigned)gs.nodeId);
  return "";
}

// A good DATA packet from the paired node.
void linkTestPacket(unsigned long now, int rssi, float snr, float ferrKhz, bool ferrOk) {
  if (!g_link.active) return;
  if (g_link.heard == 0) { g_link.rssiMin = g_link.rssiMax = rssi; g_link.snrMin = snr; }
  if (rssi < g_link.rssiMin) g_link.rssiMin = rssi;
  if (rssi > g_link.rssiMax) g_link.rssiMax = rssi;
  if (snr < g_link.snrMin)   g_link.snrMin  = snr;
  g_link.rssiSum += rssi; g_link.snrSum += snr;
  if (ferrOk) { g_link.ferrSum += ferrKhz; g_link.ferrN++; }
  if (g_link.lastPktMs) {
    unsigned long gap = now - g_link.lastPktMs;
    if (!g_link.minGapMs || gap < g_link.minGapMs) g_link.minGapMs = gap;
  }
  g_link.lastPktMs = now;
  g_link.heard++;
}

// A frame received but broken (radio CRC error, or our checksum/length wrong).
void linkTestBad() { if (g_link.active) g_link.bad++; }

// An RSSI reading taken while nothing is being received (at most one per second).
void linkTestNoise(unsigned long now, int rssi) {
  if (!g_link.active || g_link.noiseN >= LINK_NOISE_MAX) return;
  if (g_link.lastNoiseMs && now - g_link.lastNoiseMs < LINK_NOISE_PERIOD_MS) return;
  g_link.lastNoiseMs = now;
  g_link.noise[g_link.noiseN++] = (int16_t)rssi;
}

// From controlTick: end the window.
void linkTestTick(unsigned long now) {
  if (!g_link.active || now - g_link.startMs < LINK_TEST_MS) return;
  g_link.active      = false;
  g_link.endMs       = now;
  g_link.endEpoch    = epochNow();
  g_link.resultReady = true;
  Serial.printf("[Link] Done: heard %d of %d, bad %d, noise samples %d\n", g_link.heard,
                linkExpected(LINK_TEST_MS, linkInterval(g_link.minGapMs)), g_link.bad, g_link.noiseN);
}
