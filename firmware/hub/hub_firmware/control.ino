// ═══════════════════════════════════════════════════════════════════
//  CONTROL TASK — motor state machine, protection, auto mode, alerts,
//  buzzer + LED. Runs every 10 ms, never uses the network.
//
//  boot ─→ cooldown (power-on wait ≥ 3 min)   or   boot ─→ fault (fault saved before the power cut)
//  idle ─start→ requested ─CT confirms→ running ─stop→ stopping ─→ cooldown ─→ idle
//                  │ no current 10 s       │ overload / phase loss / imbalance /  ↑
//                  │ phase missing 2 s     │ dry run / inlet / level not rising / │
//                  │ (alert single_phase)  │ (phase loss → alert single_phase)    │
//                  └──────→ fault ←────────┘ max runtime                          │
//                            └──── motor_fault_clear / Serial CLEAR ──────────────┘ (→ cooldown)
//  A fault is kept in flash: it survives a power cut until the owner clears it.
//  The relay is switched ONLY by setRelay(), called only from this file.
//  Fill timer (2.7.0, fillTimerTick) and the LoRa LED only observe: they never touch the relay.
// ═══════════════════════════════════════════════════════════════════

static volatile uint8_t g_buzzPat = BZ_NONE;
static volatile bool    g_buzzNew = false;

void controlTask(void*) {
  esp_task_wdt_add(NULL);
  ctBegin();
  loraBegin();
  unsigned long tCt = 0;
  for (;;) {
    esp_task_wdt_reset();
    g_ctlBeat = g_ctlBeat + 1;
    unsigned long now = millis();
    if (now - tCt >= CT_SAMPLE_PERIOD_MS) {
      tCt = now;
      float a[3];
      ctMeasure(a);                 // ~100 ms, no lock held
      LOCK(); ctApply(a); UNLOCK();
    }
    loraPoll();                     // receive packets (locks inside)
    LOCK(); controlTick(millis()); UNLOCK();
    loraService();                  // pairing retries (locks inside)
    checkFactoryReset();
    buttonTick(millis());           // local motor button (locks inside)
    uiTick(millis());
    vTaskDelay(pdMS_TO_TICKS(10));
  }
}

// ── Small helpers (caller holds g_mx) ───────────────────────────────
unsigned long cooldownMs() {
  if (gs.cooldownOverrideMs) return gs.cooldownOverrideMs;          // Serial COOLDOWN (bench)
  unsigned long cd = (unsigned long)max(gcfg.cooldownMinutes, COOLDOWN_MIN_MIN) * 60000UL;
  return max(cd, gs.bootHoldMs);                                    // power-on wait
}
bool levelValid()  { return strcmp(gs.validity, "valid") == 0; }
bool statusOnly()  { return strcmp(gcfg.operatingMode, "status_only") == 0; }
bool motorOn()     { return gs.motor == M_REQUESTED || gs.motor == M_RUNNING; }
int  activeAlertCount() { return __builtin_popcount(gs.activeAlerts); }

time_t epochNow() { return timeSynced() ? time(nullptr) : 0; }

HubEvent newEvent(EvKind k) {
  HubEvent e; memset(&e, 0, sizeof(e));
  e.kind    = k;
  e.ms      = millis();
  e.epoch   = epochNow();
  e.level   = gs.levelPercent;
  e.amps    = gs.ampsMax;
  e.inlet   = gs.inlet1 || gs.inlet2;
  e.motorSt = gs.motor;
  strlcpy(e.validity, gs.validity, sizeof(e.validity));
  e.nodeHeard = gs.nodePaired && gs.haveNodePkt && e.ms - gs.lastNodeMs < NODE_STALE_MS;
  e.nodeRssi  = (int16_t)gs.nodeRssi;
  e.nodeSnr   = gs.nodeSnr;
  return e;
}

static HubEvent      g_lastHist;          // last history snapshot (offline de-duplication)
static unsigned long g_lastHistMs = 0;

void pushEvent(const HubEvent& e) {
  if (e.kind == EV_HISTORY) { g_lastHist = e; g_lastHistMs = e.ms ? e.ms : 1; }
  if (g_evCount == EVENT_RING) {                 // full → drop the oldest
    g_evHead = (g_evHead + 1) % EVENT_RING;
    g_evCount--;
    Serial.println(F("[Evt ] ⚠ Event buffer full, oldest dropped"));
  }
  g_ev[(g_evHead + g_evCount) % EVENT_RING] = e;
  g_evCount++;
}

void saveAlertBits() {
  Preferences p; p.begin(NVS_NAMESPACE, false);
  p.putUShort("alerts", gs.activeAlerts);
  p.end();
}

static bool timeBefore(unsigned long now, unsigned long until) { return until && (long)(now - until) < 0; }

// true = a new alert was raised (callers may beep).
bool raiseAlert(AlertType t, const String& msg) {
  if (gs.activeAlerts & (1 << t)) return false;  // already active → no duplicate
  unsigned long now = millis();
  if (timeBefore(now, gs.alertRearmAt[t])) return false;   // owner resolved it in the app: wait
  gs.alertRearmAt[t] = 0; gs.alertMuteUntil[t] = 0;
  gs.activeAlerts |= (1 << t);
  saveAlertBits();
  HubEvent e = newEvent(EV_ALERT_RAISE);
  e.alert = t;
  strlcpy(e.text, msg.c_str(), sizeof(e.text));
  pushEvent(e);
  gs.statusDirty = true;
  Serial.printf("[ALRT] ▲ %s: %s\n", ALERT_NAME[t], msg.c_str());
  return true;
}

void resolveAlert(AlertType t) {
  gs.alertRearmAt[t] = 0;                        // problem gone → the next one alerts at once
  gs.alertMuteUntil[t] = 0;
  if (!(gs.activeAlerts & (1 << t))) return;
  gs.activeAlerts &= ~(1 << t);
  saveAlertBits();
  HubEvent e = newEvent(EV_ALERT_RESOLVE);
  e.alert = t;
  pushEvent(e);
  gs.statusDirty = true;
  Serial.printf("[ALRT] ▼ %s resolved\n", ALERT_NAME[t]);
}

// The app changed this alert's doc (cloud.ino checks active alerts every 30 s).
// acknowledged → stop the repeating beep (alert stays active).
// resolved while the hub still sees the problem → clear it without writing,
//   no beep, and raise a fresh alert after ALERT_REARM_MS if it is still there.
// Never touches the motor or a motor fault.
void alertSeenInApp(AlertType t, bool resolved, unsigned long now) {
  if (!(gs.activeAlerts & (1 << t))) return;
  if (!resolved) {
    gs.alertMuteUntil[t] = (now + ALERT_MUTE_MS) | 1;
    return;
  }
  gs.activeAlerts &= ~(1 << t);
  saveAlertBits();
  gs.alertMuteUntil[t] = 0;
  gs.alertRearmAt[t] = (now + (t == A_RELAY_OFF_RUN ? ALERT_REARM_SAFETY_MS : ALERT_REARM_MS)) | 1;
  gs.statusDirty = true;
  Serial.printf("[ALRT] ✓ %s resolved in the app — quiet; raised again later if still there\n", ALERT_NAME[t]);
}

static bool alertMuted(AlertType t, unsigned long now) { return timeBefore(now, gs.alertMuteUntil[t]); }

// ── Relay + state ───────────────────────────────────────────────────
void setRelay(bool on) {
  gs.relayOn = on;
  if (on) gs.relayOnAt = millis();
  digitalWrite(RELAY_PIN, (on == RELAY_ACTIVE_HIGH) ? HIGH : LOW);
}

void setMotor(MotorSt st) {
  if (gs.motor == st) return;
  Serial.printf("[MOT ] %s → %s\n", MOTOR_ST_NAME[gs.motor], MOTOR_ST_NAME[st]);
  if (gs.motor == M_COOLDOWN) gs.bootHoldMs = 0;                     // power-on wait is over
  gs.motor       = st;
  gs.stateSince  = millis();
  gs.statusDirty = true;
  pushEvent(newEvent(EV_HISTORY));               // history on every state change
}

void resetProtection() {
  gs.overSince = gs.lossSince = gs.imbSince = gs.lostSince = 0;
  gs.dryBaseline = 0; gs.dryLowSince = 0;
  gs.inletDrySince = 0;
  gs.baseSum = 0; gs.baseN = 0; gs.runBase = 0;
  gs.stepLevel = -1; gs.stepSince = 0; gs.stepTimed = false;
}

// ── Boot: restore a saved fault, else start with the power-on wait ──
// Called once from setup() after the config and NVS are loaded.
void controlBoot() {
  Preferences p; p.begin(NVS_NAMESPACE, true);
  String f      = p.getString("flt", "");
  gs.normalAmps = p.getFloat("namps", 0);
  gs.msPerPct   = p.getUInt("msppct", 0);
  gs.highestFloat = p.getUChar("hfloat", 0);
  p.end();
  healthBoot();
  gs.stateSince = millis();
  if (!f.isEmpty()) {
    gs.motor = M_FAULT;
    strlcpy(gs.faultReason, f.c_str(), sizeof(gs.faultReason));
    Serial.printf("[SAFE] ⚠ Still in fault from before the restart: %s — clear it in the app\n", f.c_str());
  } else {
    gs.motor      = M_COOLDOWN;
    gs.bootHoldMs = POWERUP_DELAY_MS;
    Serial.printf("[MOT ] Power-on wait: no motor start for %lu s\n", cooldownMs() / 1000UL);
  }
  if (gs.normalAmps > 0 || gs.msPerPct)
    Serial.printf("[MOT ] Remembered: normal current %.2f A, fill speed %s\n", gs.normalAmps,
                  gs.msPerPct ? (String(gs.msPerPct / 1000.0f, 1) + " s per %").c_str() : "not learned");
}

static void saveFault(const char* reason) {
  Preferences p; p.begin(NVS_NAMESPACE, false);
  if (reason) p.putString("flt", reason); else p.remove("flt");
  p.end();
}

// Forget the remembered normal current + fill speed (new motor / pump, CT calibration, phases).
void forgetLearned() {
  gs.normalAmps = 0; gs.msPerPct = 0;
  Preferences p; p.begin(NVS_NAMESPACE, false);
  p.remove("namps"); p.remove("msppct");
  p.end();
  Serial.println(F("[MOT ] Remembered current + fill speed cleared"));
  healthReset();                                  // motor health baseline too
}

// Motor log for a run that reached "running". endedBy = why it stopped.
void logMotorRun(const char* endedBy) {
  if (gs.motorStartedAt == 0) return;
  HubEvent e = newEvent(EV_MOTOR_LOG);
  e.ms2    = gs.motorStartedAt;
  e.epoch2 = e.epoch ? e.epoch - (time_t)((e.ms - e.ms2) / 1000UL) : 0;
  e.level2 = gs.startLevel;
  e.amps   = gs.peakAmps;
  strlcpy(e.text,  endedBy,      sizeof(e.text));
  strlcpy(e.text2, gs.startedBy, sizeof(e.text2));
  // fill timer (2.7.0): start → first water at the inlet, then → end. -1 = never wet (null).
  e.waterArrivalS = e.fillS = -1;
  if (gs.inletFirstWet) {
    unsigned long wet = (long)(gs.inletFirstWet - e.ms2) > 0 ? gs.inletFirstWet : e.ms2;   // wet while starting → 0
    e.waterArrivalS = (int32_t)((wet - e.ms2) / 1000UL);
    e.fillS         = (int32_t)((e.ms - wet) / 1000UL);
  }
  healthRunEnd(strncmp(endedBy, "fault", 5) == 0, &e);   // fills runAvg / runPeak
  pushEvent(e);
}

// ── Tank full ───────────────────────────────────────────────────────
// Index (0 = float 1) of the lowest float whose level counts as "full" (≥ max level).
static int fullFloatIndex() {
  int n = constrain(gcfg.levelCount, 1, 5);
  for (int i = 0; i < n && i < 4; i++)
    if (gcfg.levelPct[i] >= gcfg.maxLevelPercent || gcfg.levelPct[i] >= 100) return i;
  return min(n, 4) - 1;
}

// Valid level at/above max. With a float FAULT (e.g. float 2 stuck dry) the node's wet-float
// mask still counts: a wet float at or above the full level means full → no overflow.
bool tankFull() {
  if (levelValid()) return gs.levelPercent >= gcfg.maxLevelPercent || gs.levelPercent >= 100;
  if (strcmp(gs.validity, "fault") == 0 && gs.maskValid)
    return (gs.floatMask >> fullFloatIndex()) != 0;
  return false;
}

// The last valid level was one float step below full.
bool nearFull() {
  int n = constrain(gcfg.levelCount, 1, 5);
  for (int i = 0; i < n; i++)
    if (gcfg.levelPct[i] > gs.lastValidPct) return gcfg.levelPct[i] >= gcfg.maxLevelPercent;
  return true;
}

// "" = accepted (or already on). Otherwise the reason it was refused.
String startMotor(const char* source) {
  if (motorOn()) return "";
  if (statusOnly())          return "status-only mode: motor control is off";
  if (!gcfg.motorEnabled)    return "motor disabled in settings";
  if (gs.motor == M_STOPPING) return "motor is stopping";
  if (gs.motor == M_COOLDOWN) {
    unsigned long el = millis() - gs.stateSince, cd = cooldownMs();
    return "cooldown, " + String(el >= cd ? 0 : (cd - el) / 1000UL) + " s left";
  }
  if (gs.motor == M_FAULT)   return String("motor fault: ") + gs.faultReason;
  if (gs.otaBusy)            return "firmware update in progress";
  if (tankFull())            return "tank full";
  if (!levelValid())         return String("tank level ") + gs.validity + " — check the tank node";
  String ug = ugStartBlock(source);
  if (!ug.isEmpty())         return ug;
  Serial.printf("[MOT ] Start (%s)\n", source);
  strlcpy(gs.startedBy, source, sizeof(gs.startedBy));
  gs.startLevel     = gs.levelPercent;
  gs.peakAmps       = 0;
  gs.motorStartedAt = 0;
  gs.faultReason[0] = 0;
  resetProtection();
  gs.inletWetSince = gs.inletGapSince = gs.inletFirstWet = 0;   // fill timer starts fresh
  setRelay(true);
  setMotor(M_REQUESTED);
  if (strcmp(source, "auto") == 0)
    raiseAlert(A_AUTO_START, "Motor started automatically at " + String(gs.levelPercent) + "%");
  return "";
}

// endedBy: app | serial | button | auto | tank_full | level_invalid | motor_disabled | status_only | ug_empty
String stopMotor(const char* endedBy) {
  if (!motorOn()) return "";
  Serial.printf("[MOT ] Stop (%s)\n", endedBy);
  setRelay(false);
  logMotorRun(endedBy);
  gs.motorStartedAt = 0;
  if (strcmp(endedBy, "tank_full") == 0 && gs.runBase > 0) {      // a good run: remember its current
    gs.normalAmps = gs.normalAmps > 0 ? (gs.normalAmps * 3 + gs.runBase) / 4 : gs.runBase;
    Preferences p; p.begin(NVS_NAMESPACE, false); p.putFloat("namps", gs.normalAmps); p.end();
    Serial.printf("[MOT ] Normal current remembered: %.2f A\n", gs.normalAmps);
  }
  resolveAlert(A_AUTO_START);
  setMotor(M_STOPPING);
  return "";
}

void motorFault(AlertType at, const String& reason) {
  Serial.printf("[SAFE] ⚠ Motor fault: %s — relay OFF\n", reason.c_str());
  setRelay(false);
  logMotorRun(("fault: " + reason).c_str());
  gs.motorStartedAt = 0;
  strlcpy(gs.faultReason, reason.c_str(), sizeof(gs.faultReason));
  saveFault(gs.faultReason);                      // survives a power cut
  resolveAlert(A_AUTO_START);
  raiseAlert(at, reason);
  setMotor(M_FAULT);
  buzz(BZ_FAULT);
}

// motor_fault_clear / Serial CLEAR. The motor then rests (cooldown) before it may start.
// Fault alerts are resolved even when the motor is not in fault (old alert left over).
String clearFault() {
  bool wasFault = gs.motor == M_FAULT;
  gs.faultReason[0] = 0;
  saveFault(nullptr);
  resolveAlert(A_MOTOR_FAULT);
  resolveAlert(A_SINGLE_PHASE);
  resolveAlert(A_DRY_RUN);
  resolveAlert(A_OVERLOAD);
  if (!wasFault) return "";
  Serial.println(F("[MOT ] Fault cleared → cooldown"));
  resetProtection();
  setMotor(M_COOLDOWN);
  return "";
}

// ── History snapshots (control task → works with no internet) ───────
// Every 10 min. Offline, an unchanged snapshot is skipped (keeps the flash
// queue for real changes) but at least one is kept per hour for the graph.
// Plus one on every tank-level change (see updateLevel) and motor state change.
void historyTick(unsigned long now) {
  static unsigned long tHist = 0;
  if (tHist && now - tHist < HISTORY_INTERVAL_MS) return;
  tHist = now;
  HubEvent e = newEvent(EV_HISTORY);
  bool same = g_lastHistMs && e.level == g_lastHist.level && e.motorSt == g_lastHist.motorSt &&
              e.inlet == g_lastHist.inlet && !strcmp(e.validity, g_lastHist.validity);
  if (gs.hubOnline || !same || now - g_lastHistMs >= OFFLINE_HIST_GAP_MS) pushEvent(e);
}

// ── Tank level from node (or SIM) ───────────────────────────────────
int levelToPercent(int lvl) {
  if (lvl <= 0) return 0;
  int n = constrain(gcfg.levelCount, 1, 5);
  return gcfg.levelPct[min(lvl, n) - 1];
}

void updateLevel(unsigned long now) {
  const char* v;
  int  lvl = gs.level;
  bool in1 = gs.inlet1, in2 = gs.inlet2;
  if (gs.simLevel >= 0) {
    v = "valid"; lvl = gs.simLevel;
  } else if (!gs.nodePaired) {
    v = "unknown";
  } else if (!gs.haveNodePkt || now - gs.lastNodeMs > NODE_STALE_MS) {
    v = "stale"; in1 = in2 = false;              // no fresh data → no "water entering"
  } else {
    v = gs.floatFault ? "fault" : "valid";
  }
  if (gs.simInlet >= 0) { in1 = gs.simInlet; in2 = false; }
  int pct = levelToPercent(lvl);
  bool lvlChanged = pct != gs.levelPercent && strcmp(v, "valid") == 0;
  if (pct != gs.levelPercent || strcmp(v, gs.validity) != 0 ||
      in1 != gs.inlet1 || in2 != gs.inlet2) gs.statusDirty = true;
  gs.levelPercent = pct;
  gs.validity     = v;
  if (strcmp(v, "valid") == 0) gs.lastValidPct = pct;
  gs.inlet1 = in1; gs.inlet2 = in2;
  if (lvlChanged) pushEvent(newEvent(EV_HISTORY));   // every level step is kept (graph + water filled)
}

// ── One DATA packet from the paired node (lora_link.ino). Caller holds g_mx. ──
void applyNodeData(uint8_t level, uint8_t flags, unsigned long now) {
  gs.level      = constrain((int)level, 0, 4);
  gs.inlet1     = flags & DATA_FLAG_INLET1;
  gs.inlet2     = flags & DATA_FLAG_INLET2;
  gs.floatFault = flags & DATA_FLAG_FAULT;
  gs.maskValid  = flags & DATA_FLAG_MASK_VALID;               // node fw ≥ 1.2.0
  gs.floatMask  = gs.maskValid ? (flags >> DATA_FLOAT_SHIFT) & 0x0F : 0;
  gs.lastNodeMs = now;
  gs.haveNodePkt = true;
  noteHighestFloat();
}

// Highest float ever seen wet since pairing. A float input with nothing connected reads
// the same as a dry float, so the node cannot report how many floats are fitted; this is
// what the hub has actually seen. Uses the wet-float mask (node ≥ 1.2.0), else the level.
// Only "valid" or "fault" readings with a mask count (not a PCF8574 read failure).
void noteHighestFloat() {
  int h = 0;
  if (gs.maskValid) { for (int i = 3; i >= 0; i--) if (gs.floatMask & (1 << i)) { h = i + 1; break; } }
  else if (!gs.floatFault) h = gs.level;
  if (h <= gs.highestFloat) return;
  gs.highestFloat = h;
  gs.statusDirty  = true;
  Preferences p; p.begin(NVS_NAMESPACE, false); p.putUChar("hfloat", gs.highestFloat); p.end();
  Serial.printf("[Node] Highest float seen wet: %d/4\n", h);
}

// New node paired / node forgotten: start counting again.
void resetHighestFloat() {
  gs.highestFloat = 0;
  gs.statusDirty  = true;
  Preferences p; p.begin(NVS_NAMESPACE, false); p.remove("hfloat"); p.end();
}

// ── Settings check: a bad value from the app/console never reaches the motor logic ──
// Invalid values keep the previous setting (o); some are clamped to a safe range.
void sanitizeConfig(HubConfig& n, const HubConfig& o) {
  auto kept = [](const char* what) { Serial.printf("[Cfg ] ✗ %s — previous value kept\n", what); };
  if (strcmp(n.operatingMode, "auto") && strcmp(n.operatingMode, "manual") && strcmp(n.operatingMode, "status_only")) {
    kept("operatingMode unknown"); strlcpy(n.operatingMode, o.operatingMode, sizeof(n.operatingMode));
  }
  if (!(n.alertOverloadAmps >= 0.5f && n.alertOverloadAmps <= 200.0f)) {
    kept("overload amps must be 0.5–200 A"); n.alertOverloadAmps = o.alertOverloadAmps;
  }
  bool lvOk = n.levelCount >= 1 && n.levelCount <= 5;
  for (int i = 0; lvOk && i < n.levelCount; i++)
    if (n.levelPct[i] < 1 || n.levelPct[i] > 100 || (i && n.levelPct[i] <= n.levelPct[i - 1])) lvOk = false;
  if (!lvOk) {
    kept("levelPercentages must rise, 1–100");
    n.levelCount = o.levelCount; memcpy(n.levelPct, o.levelPct, sizeof(n.levelPct));
  }
  if (!(n.minLevelPercent >= 0 && n.minLevelPercent < n.maxLevelPercent && n.maxLevelPercent <= 100)) {
    kept("need 0 ≤ min level < max level ≤ 100");
    n.minLevelPercent = o.minLevelPercent; n.maxLevelPercent = o.maxLevelPercent;
  }
  n.cooldownMinutes  = constrain(n.cooldownMinutes, COOLDOWN_MIN_MIN, 120);
  n.alertLowLevelPct = constrain(n.alertLowLevelPct, 0, 100);
  n.alertOfflineMin  = constrain(n.alertOfflineMin, 1, 1440);
  n.motorPhases      = n.motorPhases == 3 ? 3 : 1;
  n.inletWaitSec     = n.inletWaitSec <= 0 ? 0 : constrain(n.inletWaitSec, INLET_WAIT_MIN_S, INLET_WAIT_MAX_S);
  n.maxRunMinutes    = constrain(n.maxRunMinutes, MAX_RUN_MIN_MIN, MAX_RUN_MAX_MIN);
  n.noRiseMinutes    = n.noRiseMinutes <= 0 ? 0 : constrain(n.noRiseMinutes, NO_RISE_MIN_MIN, NO_RISE_MAX_MIN);
  n.startGraceSec    = constrain(n.startGraceSec, 0, START_GRACE_MAX_S);
}

// ── App command time check (cloud.ino). age = seconds since createdAt. ──
// No clock → only motor_off runs (always safe). Too old or dated in the future → expired.
CmdVerdict commandCheck(const String& cmd, bool synced, long age, String& why) {
  if (!synced) {
    if (cmd == "motor_off") return CMD_RUN;
    why = "hub clock not set yet — try again in a minute";
    return CMD_FAILED;
  }
  if (age > CMD_EXPIRY_SEC)  { why = "older than 2 min"; return CMD_EXPIRED; }
  if (age < -CMD_EXPIRY_SEC) { why = "created in the future (clock mismatch)"; return CMD_EXPIRED; }
  return CMD_RUN;
}

// ── Level not rising: limit for the current float step (0 = rule off) ──
static unsigned long noRiseLimitMs() {
  if (gcfg.noRiseMinutes > 0) return (unsigned long)gcfg.noRiseMinutes * 60000UL;
  if (!gs.msPerPct) return 0;                                  // not learned yet (first good run)
  int n = constrain(gcfg.levelCount, 1, 5), next = 100;
  for (int i = 0; i < n; i++) if (gcfg.levelPct[i] > gs.stepLevel) { next = gcfg.levelPct[i]; break; }
  int dp = max(next - gs.stepLevel, 5);
  return max(NO_RISE_MIN_MS, (unsigned long)NO_RISE_FACTOR * gs.msPerPct * (unsigned long)dp);
}

static void learnFillSpeed(unsigned long ms, int dPct) {
  if (dPct <= 0) return;
  uint32_t perPct = ms / (unsigned long)dPct;
  uint32_t old = gs.msPerPct;
  gs.msPerPct = old ? (old * 3 + perPct) / 4 : perPct;
  if (!old || gs.msPerPct > old + old / 20 || gs.msPerPct + old / 20 < old) {   // changed > 5 %
    Preferences p; p.begin(NVS_NAMESPACE, false); p.putUInt("msppct", gs.msPerPct); p.end();
  }
  Serial.printf("[MOT ] Fill speed %.1f s per %% (step took %lu s)\n", gs.msPerPct / 1000.0f, ms / 1000UL);
}

// ── Fill timer (2.7.0) — observe only, never switches the relay ─────
// inletWetSince = when inletFlowDetected went false → true while the motor runs (requested or
// running) with valid node data. Cleared when the motor stops or faults, when the node data is
// not valid, or after the inlet has been dry INLET_WET_GAP_MS (a shorter dry gap is ignored).
// inletFirstWet keeps the first wet time of the run for the motor log.
void fillTimerTick(unsigned long now) {
  bool wet = gs.inlet1 || gs.inlet2;
  bool ok  = motorOn() && (levelValid() || gs.simInlet >= 0);
  bool was = gs.inletPrevWet;
  gs.inletPrevWet = wet;
  if (!motorOn()) gs.inletFirstWet = 0;            // the run is over (already logged)
  if (!ok) {
    if (gs.inletWetSince) { gs.inletWetSince = 0; gs.statusDirty = true; }
    gs.inletGapSince = 0;
    return;
  }
  if (gs.inletWetSince) {
    if (wet) gs.inletGapSince = 0;
    else {
      if (!gs.inletGapSince) gs.inletGapSince = now;
      if (now - gs.inletGapSince >= INLET_WET_GAP_MS) {
        gs.inletWetSince = 0; gs.inletGapSince = 0; gs.statusDirty = true;
      }
    }
  } else if (wet && !was) {
    gs.inletWetSince = now | 1;                    // never 0 while set
    gs.inletGapSince = 0;
    if (!gs.inletFirstWet) gs.inletFirstWet = gs.inletWetSince;
    gs.statusDirty = true;
    Serial.printf("[FILL] Water at the inlet after %lu s\n",
                  (now - (gs.motorStartedAt ? gs.motorStartedAt : gs.relayOnAt)) / 1000UL);
  }
}

// ── Current-based protection ────────────────────────────────────────
void motorProtect(unsigned long now) {
  int   n = (gcfg.motorPhases == 3) ? 3 : 1;
  float mx = 0, mn = 1e9, sum = 0;
  for (int i = 0; i < n; i++) { mx = max(mx, gs.ct[i]); mn = min(mn, gs.ct[i]); sum += gs.ct[i]; }
  float avg   = sum / n;
  bool  anyOn = mx > CT_RUNNING_A;
  bool  allOn = mn > CT_RUNNING_A;
  unsigned long inState = now - gs.stateSince;
  if (gs.relayOn && mx > gs.peakAmps) gs.peakAmps = mx;

  // current with the relay OFF: contactor stuck, or started by hand at the starter.
  // The hub cannot stop it → loud alert (repeats on the buzzer) until the current is gone.
  if (!gs.relayOn && anyOn && gs.motor != M_STOPPING) {
    if (!gs.relayOffAmpsSince) gs.relayOffAmpsSince = now;
    if (now - gs.relayOffAmpsSince > RELAY_OFF_CURRENT_MS && !(gs.activeAlerts & (1 << A_RELAY_OFF_RUN))) {
      Serial.printf("[SAFE] ⚠ %.1f A while the relay is OFF — contactor stuck or started at the starter\n", mx);
      if (raiseAlert(A_RELAY_OFF_RUN, "Motor running but the hub relay is OFF (" + String(mx, 1) +
                     " A): contactor stuck or started at the starter. Switch it off at the starter."))
        buzz(BZ_FAULT);
    }
  } else {
    gs.relayOffAmpsSince = 0;
    if (!anyOn) resolveAlert(A_RELAY_OFF_RUN);
  }

  if (gs.motor == M_REQUESTED) {
    if (allOn) {
      gs.motorStartedAt = now;
      gs.lossSince = 0;
      setMotor(M_RUNNING);
      healthRunStart(now);
    } else if (anyOn) {                            // 3-phase: some phases only = single-phasing
      if (!gs.lossSince) gs.lossSince = now;
      if (now - gs.lossSince > START_PHASE_MS) {
        int dead = 0; for (int i = 0; i < n; i++) if (gs.ct[i] <= CT_RUNNING_A) { dead = i; break; }
        motorFault(A_SINGLE_PHASE, "phase missing at start (L" + String(dead + 1) + ")");
      }
    } else if (inState > MOTOR_CONFIRM_MS) {
      motorFault(A_MOTOR_FAULT, "no current after start");
    }

  } else if (gs.motor == M_RUNNING) {
    unsigned long ran = now - gs.motorStartedAt;
    if (ran > (unsigned long)gcfg.maxRunMinutes * 60000UL) {
      motorFault(A_MOTOR_FAULT, "max runtime " + String(gcfg.maxRunMinutes) + " min reached"); return;
    }

    // overload: any phase above the owner's limit for 3 s. During the start grace only
    // above START_OVERLOAD_X × the limit (inrush / star period), so a locked rotor still trips.
    unsigned long grace = (unsigned long)gcfg.startGraceSec * 1000UL;
    float lim = gcfg.alertOverloadAmps * (ran < grace ? START_OVERLOAD_X : 1.0f);
    if (mx > lim) {
      if (!gs.overSince) gs.overSince = now;
      if (now - gs.overSince > OVERLOAD_MS) {
        motorFault(A_OVERLOAD, "overload " + String(mx, 1) + " A > " + String(lim, 1) + " A");
        return;
      }
    } else gs.overSince = 0;

    // current gone completely (pump tripped / wire off)
    if (!anyOn) {
      if (!gs.lostSince) gs.lostSince = now;
      if (now - gs.lostSince > CURRENT_LOST_MS) { motorFault(A_MOTOR_FAULT, "current lost while running"); return; }
    } else gs.lostSince = 0;

    if (n == 3 && anyOn) {
      int lowPh = 0; for (int i = 1; i < 3; i++) if (gs.ct[i] < gs.ct[lowPh]) lowPh = i;
      if (mn < PHASE_LOSS_RATIO * mx) {
        if (!gs.lossSince) gs.lossSince = now;
        if (now - gs.lossSince > PHASE_LOSS_MS) {
          motorFault(A_SINGLE_PHASE, "phase loss on L" + String(lowPh + 1)); return;
        }
      } else gs.lossSince = 0;
      float imb = (mx - mn) / mx;
      if (imb > IMBALANCE_RATIO) {
        if (!gs.imbSince) gs.imbSince = now;
        if (now - gs.imbSince > IMBALANCE_MS) {
          motorFault(A_MOTOR_FAULT, "phase imbalance " + String((int)(imb * 100)) + "%"); return;
        }
      } else gs.imbSince = 0;
    }

    // dry run: learn the normal current (5 s average after 20 s), then watch for a drop.
    // If this run's current is already under 60 % of the remembered normal current of good
    // runs, the pump is dry from the start → use the remembered value as the baseline.
    unsigned long learnAt = max(DRYRUN_LEARN_MS, grace + 5000UL);
    if (gs.dryBaseline == 0) {
      if (ran >= learnAt && anyOn) { gs.baseSum += avg; gs.baseN++; }
      if (gs.baseN && ran >= learnAt + DRYRUN_LEARN_WIN_MS) {
        gs.runBase = (float)(gs.baseSum / gs.baseN);
        if (gs.normalAmps > 0 && gs.runBase < DRYRUN_RATIO * gs.normalAmps) {
          gs.dryBaseline = gs.normalAmps;
          Serial.printf("[MOT ] ⚠ Current %.2f A is under 60%% of the normal %.2f A\n", gs.runBase, gs.normalAmps);
        } else {
          gs.dryBaseline = gs.runBase;
          Serial.printf("[MOT ] Dry-run baseline %.2f A\n", gs.runBase);
        }
      }
    } else if (avg < DRYRUN_RATIO * gs.dryBaseline) {
      if (!gs.dryLowSince) gs.dryLowSince = now;
      if (now - gs.dryLowSince > DRYRUN_MS) {
        motorFault(A_DRY_RUN, "dry run: " + String(avg, 1) + " A < 60% of " + String(gs.dryBaseline, 1) + " A");
        return;
      }
    } else gs.dryLowSince = 0;

    // inlet no-water: running, node data fresh, inlet probe dry for inletWaitSeconds
    if (gcfg.inletWaitSec > 0 && (levelValid() || gs.simInlet >= 0)) {
      if (gs.inlet1 || gs.inlet2) gs.inletDrySince = 0;
      else {
        if (!gs.inletDrySince) gs.inletDrySince = now;
        if (now - gs.inletDrySince >= (unsigned long)gcfg.inletWaitSec * 1000UL) {
          motorFault(A_DRY_RUN, "No water at inlet for " + String(gcfg.inletWaitSec) +
                                " s — dry run or motor not working");
          return;
        }
      }
    } else gs.inletDrySince = 0;           // rule off or no fresh node data → don't count

    // level not rising: broken/stuck float, closed valve, burst pipe or a pump that moves no water.
    // Times each float step; learns the fill speed from whole steps (stepTimed).
    if (levelValid()) {
      if (gs.stepLevel < 0) {
        gs.stepLevel = gs.levelPercent; gs.stepSince = now; gs.stepTimed = false;
      } else if (gs.levelPercent > gs.stepLevel) {
        if (gs.stepTimed) learnFillSpeed(now - gs.stepSince, gs.levelPercent - gs.stepLevel);
        gs.stepLevel = gs.levelPercent; gs.stepSince = now; gs.stepTimed = true;
      } else if (gs.levelPercent < gs.stepLevel) {   // water used faster than filled: restart timing
        gs.stepLevel = gs.levelPercent; gs.stepSince = now; gs.stepTimed = false;
      }
    }
    unsigned long riseLim = gs.stepLevel >= 0 ? noRiseLimitMs() : 0;
    if (riseLim && now - gs.stepSince > riseLim) {
      motorFault(A_MOTOR_FAULT, "Tank level not rising for " + String(riseLim / 60000UL) +
                                " min — check floats, valve, pipe or pump");
      return;
    }

  } else if (gs.motor == M_STOPPING) {
    if (!anyOn || inState > MOTOR_STOP_MS) {
      if (anyOn) Serial.println(F("[MOT ] ⚠ Current still present after relay off — check contactor"));
      setMotor(M_COOLDOWN);
    }

  } else if (gs.motor == M_COOLDOWN) {
    if (inState >= cooldownMs()) setMotor(M_IDLE);
  }
}

// ── Level rules: tank full, low water, node offline, auto mode ──────
void levelRules(unsigned long now) {
  bool valid = levelValid();

  // tank full — stops the motor in every mode, even after a manual start
  bool full = tankFull();
  if (full && motorOn()) {
    stopMotor("tank_full");
    raiseAlert(A_TANK_FULL, "Tank full (" + String(gs.levelPercent) + "%) — motor stopped");
    buzz(BZ_TANK_FULL);
  } else if (valid && gs.levelPercent < gcfg.maxLevelPercent) {
    resolveAlert(A_TANK_FULL);
  }

  // critical low water
  if (valid && gs.levelPercent <= gcfg.alertLowLevelPct)
    raiseAlert(A_LOW_WATER, "Water level " + String(gs.levelPercent) + "% (alert at " + String(gcfg.alertLowLevelPct) + "%)");
  else if (valid)
    resolveAlert(A_LOW_WATER);

  // node offline
  if (gs.nodePaired && gs.simLevel < 0) {
    unsigned long heard = gs.haveNodePkt ? gs.lastNodeMs : 0;
    unsigned long lim   = (unsigned long)max(1, gcfg.alertOfflineMin) * 60000UL;
    if (now - heard > lim)
      raiseAlert(A_NODE_OFFLINE, "No signal from tank node for " + String(gcfg.alertOfflineMin) + " min");
    else if (gs.haveNodePkt && now - gs.lastNodeMs < NODE_STALE_MS)
      resolveAlert(A_NODE_OFFLINE);
  } else if (gs.simLevel >= 0 || !gs.nodePaired) {
    resolveAlert(A_NODE_OFFLINE);
  }

  // motor disabled by owner → stop
  if (!gcfg.motorEnabled && motorOn()) stopMotor("motor_disabled");
  if (statusOnly() && motorOn())       stopMotor("status_only");

  // level not valid while running → stop, in EVERY mode (manual too): without a level the
  // hub cannot see "tank full". 2 min grace, none when the tank was one step below full.
  if (!valid && motorOn()) {
    if (!gs.invalidSince) gs.invalidSince = now;
    bool quick = nearFull();
    if (now - gs.invalidSince >= (quick ? 0UL : LEVEL_INVALID_STOP_MS)) {
      stopMotor("level_invalid");
      raiseAlert(A_NODE_OFFLINE, String("Tank level ") + gs.validity +
                 (quick ? " near full" : " for 2 min") + " — motor stopped");
      gs.invalidSince = 0;
    }
  } else gs.invalidSince = 0;

  // AUTO mode
  if (!gs.autoMode || statusOnly() || !gcfg.motorEnabled || !valid) {
    gs.autoLowSince = 0;
    return;
  }
  if (gs.motor == M_IDLE && gs.levelPercent <= gcfg.minLevelPercent) {
    if (!gs.autoLowSince) {
      gs.autoLowSince = now;
      Serial.printf("[AUTO] Level %d%% ≤ %d%% → start in %lu s\n",
                    gs.levelPercent, gcfg.minLevelPercent, AUTO_START_DELAY_MS / 1000UL);
    }
    if (now - gs.autoLowSince >= AUTO_START_DELAY_MS) {
      gs.autoLowSince = 0;
      String why = startMotor("auto");
      if (!why.isEmpty()) Serial.printf("[AUTO] ✗ Start refused: %s\n", why.c_str());
    }
  } else {
    gs.autoLowSince = 0;
  }
}

void controlTick(unsigned long now) {
  linkTestTick(now);                             // 2.6.2: link check window (observe only)
  if (gs.scanUntil && now >= gs.scanUntil) {     // scan over → push scanActive=false at once
    gs.scanUntil = 0;
    gs.statusDirty = true;
    Serial.println(F("[LoRa] Discovery scan ended"));
  }
  updateLevel(now);
  fillTimerTick(now);           // 2.7.0, observe only
  historyTick(now);
  ugUpdate(now);
  motorProtect(now);
  healthEval(now);              // advice only, never switches the relay
  ugRules(now);                 // before levelRules: a UG-empty stop is logged as "ug_empty"
  levelRules(now);
}

// ═══════════════════════════════════════════════════════════════════
//  BUZZER + LED (non-blocking)
// ═══════════════════════════════════════════════════════════════════
// on/off durations in ms, 0-terminated
static const uint16_t BZ_SEQ_FULL[]    = {150, 150, 150, 0};
static const uint16_t BZ_SEQ_FAULT[]   = {600, 300, 600, 300, 600, 0};
static const uint16_t BZ_SEQ_OFFLINE[] = {800, 0};
static const uint16_t BZ_SEQ_REFUSED[] = {120, 0};
static const uint16_t BZ_SEQ_CHIRP2[]  = {120, 120, 120, 0};
static const uint16_t BZ_SEQ_BEEP1[]   = {300, 0};
static const uint16_t BZ_SEQ_REF3[]    = {90, 90, 90, 90, 90, 0};

void buzz(uint8_t pattern) { g_buzzPat = pattern; g_buzzNew = true; }

void uiTick(unsigned long now) {
  // ── buzzer ──
  static const uint16_t* seq = nullptr;
  static uint8_t  step = 0;
  static unsigned long stepAt = 0, lastOfflineBeep = 0;
  if (g_buzzNew) {
    g_buzzNew = false;
    switch (g_buzzPat) {
      case BZ_TANK_FULL:    seq = BZ_SEQ_FULL;    break;
      case BZ_FAULT:        seq = BZ_SEQ_FAULT;   break;
      case BZ_NODE_OFFLINE: seq = BZ_SEQ_OFFLINE; break;
      case BZ_REFUSED:      seq = BZ_SEQ_REFUSED; break;
      case BZ_CHIRP2:       seq = BZ_SEQ_CHIRP2;  break;
      case BZ_BEEP1:        seq = BZ_SEQ_BEEP1;   break;
      case BZ_REFUSED3:     seq = BZ_SEQ_REF3;    break;
      default:              seq = nullptr;
    }
    step = 0; stepAt = now;
    if (BUZZER_PIN >= 0) digitalWrite(BUZZER_PIN, seq ? HIGH : LOW);
  } else if (seq && now - stepAt >= seq[step]) {
    step++; stepAt = now;
    if (seq[step] == 0) { seq = nullptr; if (BUZZER_PIN >= 0) digitalWrite(BUZZER_PIN, LOW); }
    else if (BUZZER_PIN >= 0) digitalWrite(BUZZER_PIN, (step % 2 == 0) ? HIGH : LOW);
  }
  // motor running with the relay OFF: fault beeps every 30 s until the current is gone
  static unsigned long lastRelayBeep = 0;
  if ((gs.activeAlerts & (1 << A_RELAY_OFF_RUN)) && !alertMuted(A_RELAY_OFF_RUN, now) &&
      !seq && now - lastRelayBeep > 30000UL) {
    lastRelayBeep = now;
    buzz(BZ_FAULT);
  }
  // node offline: 1 long beep every 60 s while the alert is active (owner can turn it off: config buzzerNodeOffline)
  if (gcfg.beepNodeOffline && (gs.activeAlerts & (1 << A_NODE_OFFLINE)) && !alertMuted(A_NODE_OFFLINE, now) &&
      !seq && now - lastOfflineBeep > 60000UL) {
    lastOfflineBeep = now;
    buzz(BZ_NODE_OFFLINE);
  }

  // ── LoRa LED (2.7.0): 50 ms flash per accepted DATA packet, plus one every second while
  //    the motor runs. Non-blocking (compares millis()). ──
  if (LORA_LED_PIN >= 0) {
    bool pkt = gs.loraFlashAt && now - gs.loraFlashAt < LORA_LED_FLASH_MS;
    bool run = motorOn() && (now % LORA_LED_RUN_MS) < LORA_LED_FLASH_MS;
    digitalWrite(LORA_LED_PIN, (pkt || run) ? HIGH : LOW);
  }

  // ── LED: off=booting, slow=setup, fast=connecting, solid=online, double=fault ──
  if (STATUS_LED_PIN < 0) return;
  bool on;
  if (gs.motor == M_FAULT) {
    unsigned long t = now % 1000;                  // blink-blink-pause
    on = (t < 100) || (t >= 250 && t < 350);
  } else switch (g_ledMode) {
    case LED_SETUP:      on = (now / 1000) % 2;  break;
    case LED_CONNECTING: on = (now / 150)  % 2;  break;
    case LED_ONLINE:     on = gs.hubOnline ? true : (now / 150) % 2; break;
    default:             on = false;
  }
  digitalWrite(STATUS_LED_PIN, on ? HIGH : LOW);
}
