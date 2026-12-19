// ═══════════════════════════════════════════════════════════════════
//  CONTROL TASK — motor state machine, protection, auto mode, alerts,
//  buzzer + LED. Runs every 10 ms, never uses the network.
//
//  idle ─start→ requested ─CT confirms→ running ─stop→ stopping ─→ cooldown ─→ idle
//                  │ no current 10 s       │ overload / phase loss /         ↑
//                  └──────→ fault ←────────┘ imbalance / dry run / 2 h max   │
//                            └──── motor_fault_clear / Serial CLEAR ─────────┘ (→ idle)
//  The relay is switched ONLY by setRelay(), called only from this file.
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
  return gs.cooldownOverrideMs ? gs.cooldownOverrideMs
                               : (unsigned long)gcfg.cooldownMinutes * 60000UL;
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

void raiseAlert(AlertType t, const String& msg) {
  if (gs.activeAlerts & (1 << t)) return;        // already active → no duplicate
  gs.activeAlerts |= (1 << t);
  saveAlertBits();
  HubEvent e = newEvent(EV_ALERT_RAISE);
  e.alert = t;
  strlcpy(e.text, msg.c_str(), sizeof(e.text));
  pushEvent(e);
  gs.statusDirty = true;
  Serial.printf("[ALRT] ▲ %s: %s\n", ALERT_NAME[t], msg.c_str());
}

void resolveAlert(AlertType t) {
  if (!(gs.activeAlerts & (1 << t))) return;
  gs.activeAlerts &= ~(1 << t);
  saveAlertBits();
  HubEvent e = newEvent(EV_ALERT_RESOLVE);
  e.alert = t;
  pushEvent(e);
  gs.statusDirty = true;
  Serial.printf("[ALRT] ▼ %s resolved\n", ALERT_NAME[t]);
}

// ── Relay + state ───────────────────────────────────────────────────
void setRelay(bool on) {
  gs.relayOn = on;
  if (on) gs.relayOnAt = millis();
  digitalWrite(RELAY_PIN, (on == RELAY_ACTIVE_HIGH) ? HIGH : LOW);
}

void setMotor(MotorSt st) {
  if (gs.motor == st) return;
  Serial.printf("[MOT ] %s → %s\n", MOTOR_ST_NAME[gs.motor], MOTOR_ST_NAME[st]);
  gs.motor       = st;
  gs.stateSince  = millis();
  gs.statusDirty = true;
  pushEvent(newEvent(EV_HISTORY));               // history on every state change
}

void resetProtection() {
  gs.overSince = gs.lossSince = gs.imbSince = gs.lostSince = 0;
  gs.dryBaseline = 0; gs.dryLowSince = 0;
  gs.inletDrySince = 0;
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
  pushEvent(e);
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
  if (levelValid() && (gs.levelPercent >= gcfg.maxLevelPercent || gs.levelPercent >= 100))
    return "tank full";
  String ug = ugStartBlock(source);
  if (!ug.isEmpty())         return ug;
  Serial.printf("[MOT ] Start (%s)\n", source);
  strlcpy(gs.startedBy, source, sizeof(gs.startedBy));
  gs.startLevel     = gs.levelPercent;
  gs.peakAmps       = 0;
  gs.motorStartedAt = 0;
  gs.faultReason[0] = 0;
  resetProtection();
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
  resolveAlert(A_AUTO_START);
  raiseAlert(at, reason);
  setMotor(M_FAULT);
  buzz(BZ_FAULT);
}

// motor_fault_clear / Serial CLEAR
String clearFault() {
  if (gs.motor != M_FAULT) return "";
  Serial.println(F("[MOT ] Fault cleared"));
  gs.faultReason[0] = 0;
  resolveAlert(A_MOTOR_FAULT);
  resolveAlert(A_DRY_RUN);
  resolveAlert(A_OVERLOAD);
  resetProtection();
  setMotor(M_IDLE);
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
  gs.inlet1 = in1; gs.inlet2 = in2;
  if (lvlChanged) pushEvent(newEvent(EV_HISTORY));   // every level step is kept (graph + water filled)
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

  if (gs.motor == M_REQUESTED) {
    if (allOn) {
      gs.motorStartedAt = now;
      setMotor(M_RUNNING);
    } else if (inState > MOTOR_CONFIRM_MS) {
      motorFault(A_MOTOR_FAULT, anyOn ? "phase missing at start" : "no current after start");
    }

  } else if (gs.motor == M_RUNNING) {
    unsigned long ran = now - gs.motorStartedAt;
    if (ran > MOTOR_MAX_RUNTIME_MS) { motorFault(A_MOTOR_FAULT, "max runtime 2 h reached"); return; }

    // overload: any phase above the owner's limit for 3 s
    if (mx > gcfg.alertOverloadAmps) {
      if (!gs.overSince) gs.overSince = now;
      if (now - gs.overSince > OVERLOAD_MS) {
        motorFault(A_OVERLOAD, "overload " + String(mx, 1) + " A > " + String(gcfg.alertOverloadAmps, 1) + " A");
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
          motorFault(A_MOTOR_FAULT, "phase loss on L" + String(lowPh + 1)); return;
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

    // dry run: learn the normal current after 20 s, then watch for a drop
    if (gs.dryBaseline == 0) {
      if (ran >= DRYRUN_LEARN_MS && anyOn) {
        gs.dryBaseline = avg;
        Serial.printf("[MOT ] Dry-run baseline %.2f A\n", avg);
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
  bool full = valid && (gs.levelPercent >= gcfg.maxLevelPercent || gs.levelPercent >= 100);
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

  // AUTO mode
  if (!gs.autoMode || statusOnly() || !gcfg.motorEnabled) {
    gs.autoLowSince = 0; gs.invalidSince = 0;
    return;
  }
  if (!valid) {
    gs.autoLowSince = 0;
    if (motorOn()) {
      if (!gs.invalidSince) gs.invalidSince = now;
      if (now - gs.invalidSince > LEVEL_INVALID_STOP_MS) {
        stopMotor("level_invalid");
        raiseAlert(A_NODE_OFFLINE, "Tank level unknown for 2 min — motor stopped (auto)");
        gs.invalidSince = 0;
      }
    } else gs.invalidSince = 0;
    return;
  }
  gs.invalidSince = 0;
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
  if (gs.scanUntil && now >= gs.scanUntil) {     // scan over → push scanActive=false at once
    gs.scanUntil = 0;
    gs.statusDirty = true;
    Serial.println(F("[LoRa] Discovery scan ended"));
  }
  updateLevel(now);
  historyTick(now);
  ugUpdate(now);
  motorProtect(now);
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
  // node offline: 1 long beep every 60 s while the alert is active
  if ((gs.activeAlerts & (1 << A_NODE_OFFLINE)) && !seq && now - lastOfflineBeep > 60000UL) {
    lastOfflineBeep = now;
    buzz(BZ_NODE_OFFLINE);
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
