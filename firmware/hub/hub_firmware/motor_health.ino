// ═══════════════════════════════════════════════════════════════════
//  MOTOR HEALTH — learns the normal running current and watches it over
//  many runs. ADVICE ONLY: never switches the relay. The real trips
//  (overload, phase loss / single-phasing, imbalance > 30 %, dry run,
//  current lost) stay in motorProtect() in control.ino.
//
//  status motorHealth: unknown | good | watch | service  (+ motorHealthReason)
//    service  single_phase alert active (phase loss trip, until cleared)
//             current imbalance > 20 % for 10 s       → alert current_imbalance
//             last-7-run average ≥ 130 % of baseline  → alert current_drift
//    watch    imbalance > 10 %, 7-run average > 115 %,
//             > 6 starts in 1 hour                    → alert short_cycling
//    unknown  fewer than 3 runs learned (and nothing above)
//
//  Baseline = average of the first 5 good runs (a run that reached
//  "running", gave ≥ 5 s of samples taken 30 s or more after the start,
//  and did not end in a fault). It is then FROZEN, so slow drift shows.
//  Relearn: app command "baseline_reset", Serial FORGET, CT CAL, or a
//  change of motorPhases. All functions: caller holds g_mx.
// ═══════════════════════════════════════════════════════════════════

static void healthSave() {
  Preferences p; p.begin(NVS_NAMESPACE, false);
  p.putFloat("h_base", gs.hBase);
  p.putBytes("h_ph", gs.hBasePh, sizeof(gs.hBasePh));
  p.putUChar("h_n", gs.hLearnN);
  p.putBytes("h_hist", gs.hHist, sizeof(gs.hHist));
  p.putUChar("h_hn", gs.hHistN);
  p.end();
}

void healthBoot() {
  Preferences p; p.begin(NVS_NAMESPACE, true);
  gs.hBase   = p.getFloat("h_base", 0);
  gs.hLearnN = min((int)p.getUChar("h_n", 0), HEALTH_LEARN_RUNS);
  gs.hHistN  = min((int)p.getUChar("h_hn", 0), HEALTH_DRIFT_RUNS);
  if (p.getBytesLength("h_ph") == sizeof(gs.hBasePh))  p.getBytes("h_ph", gs.hBasePh, sizeof(gs.hBasePh));
  if (p.getBytesLength("h_hist") == sizeof(gs.hHist))  p.getBytes("h_hist", gs.hHist, sizeof(gs.hHist));
  else gs.hHistN = 0;
  p.end();
  if (gs.hLearnN) Serial.printf("[HLTH] Baseline %.2f A from %d run(s)\n", gs.hBase, gs.hLearnN);
}

// Forget the baseline and the run history (new pump, CT calibration, other phases).
void healthReset() {
  gs.hBase = 0; gs.hLearnN = 0; gs.hHistN = 0; gs.hLastAvg = 0;
  memset(gs.hBasePh, 0, sizeof(gs.hBasePh));
  memset(gs.hHist, 0, sizeof(gs.hHist));
  gs.hVsBasePct = -1; gs.hImbPct = -1;
  Preferences p; p.begin(NVS_NAMESPACE, false);
  p.remove("h_base"); p.remove("h_ph"); p.remove("h_n"); p.remove("h_hist"); p.remove("h_hn");
  p.end();
  resolveAlert(A_DRIFT);
  resolveAlert(A_IMBALANCE);
  gs.statusDirty = true;
  Serial.println(F("[HLTH] Baseline cleared — learning the normal current again"));
}

static int startsInWindow(unsigned long now) {
  int c = 0;
  for (int i = 0; i < gs.hStartsN; i++) if (now - gs.hStarts[i] < HEALTH_STARTS_WINDOW_MS) c++;
  return c;
}

// Motor confirmed running (requested → running).
void healthRunStart(unsigned long now) {
  if (gs.hStartsN == HEALTH_STARTS_MAX + 1) {                 // keep the newest 7 starts
    memmove(gs.hStarts, gs.hStarts + 1, sizeof(gs.hStarts[0]) * HEALTH_STARTS_MAX);
    gs.hStartsN--;
  }
  gs.hStarts[gs.hStartsN++] = now;
  gs.hRunSum = 0; gs.hRunImbSum = 0; gs.hRunN = 0; gs.hRunPeak = 0;
  memset(gs.hRunPhSum, 0, sizeof(gs.hRunPhSum));
  gs.hLastSample = 0;
  gs.hImbHighSince = gs.hImbOkSince = 0;
  int st = startsInWindow(now);
  if (st > HEALTH_STARTS_MAX)
    raiseAlert(A_SHORT_CYCLE, "Motor started " + String(st) + " times in the last hour — check floats, "
                              "leaks or the min/max levels");
}

// Every control tick while running. Uses each new CT reading (every 0.5 s) once settled.
void healthSample(unsigned long now) {
  if (gs.motor != M_RUNNING || !gs.motorStartedAt) return;
  if (now - gs.motorStartedAt < HEALTH_SETTLE_MS) return;
  if (gs.hLastSample && now - gs.hLastSample < CT_SAMPLE_PERIOD_MS) return;
  gs.hLastSample = now;
  int n = (gcfg.motorPhases == 3) ? 3 : 1;
  float mx = 0, sum = 0, mn = 1e9;
  for (int i = 0; i < n; i++) { mx = max(mx, gs.ct[i]); mn = min(mn, gs.ct[i]); sum += gs.ct[i]; }
  float avg = sum / n;
  if (mn <= CT_RUNNING_A) return;               // a phase is out: motorProtect handles it, don't learn it
  gs.hRunSum += avg; gs.hRunN++;
  for (int i = 0; i < n; i++) gs.hRunPhSum[i] += gs.ct[i];
  if (mx > gs.hRunPeak) gs.hRunPeak = mx;
  if (gs.hBase > 0) gs.hVsBasePct = avg / gs.hBase * 100.0f;

  if (n == 3) {
    float imb = (mx - avg) / avg * 100.0f;
    gs.hRunImbSum += imb;
    gs.hImbPct = imb;
    if (imb > HEALTH_IMB_SERVICE_PCT) {
      gs.hImbOkSince = 0;
      if (!gs.hImbHighSince) gs.hImbHighSince = now;
      if (now - gs.hImbHighSince >= HEALTH_IMB_ALERT_MS)
        raiseAlert(A_IMBALANCE, "Phase currents unbalanced " + String((int)imb) +
                                "% — check the supply voltage or the motor winding");
    } else {
      gs.hImbHighSince = 0;
      if (imb <= HEALTH_IMB_WATCH_PCT) {
        if (!gs.hImbOkSince) gs.hImbOkSince = now;
        if (now - gs.hImbOkSince >= HEALTH_IMB_CLEAR_MS) resolveAlert(A_IMBALANCE);
      } else gs.hImbOkSince = 0;
    }
  }
}

static float driftPct() {
  if (gs.hBase <= 0 || gs.hHistN < HEALTH_DRIFT_RUNS) return -1;
  float s = 0;
  for (int i = 0; i < gs.hHistN; i++) s += gs.hHist[i];
  return s / gs.hHistN / gs.hBase * 100.0f;
}

// Run ended (stop or fault). Fills the motor log's runAvg / runPeak, learns good runs.
void healthRunEnd(bool fault, HubEvent* log) {
  bool counted = gs.hRunN >= HEALTH_MIN_SAMPLES;
  float avg = counted ? (float)(gs.hRunSum / gs.hRunN) : 0;
  if (log) { log->runAvg = avg; log->runPeak = counted ? gs.hRunPeak : 0; }
  int n = (gcfg.motorPhases == 3) ? 3 : 1;
  if (counted && n == 3) gs.hImbPct = (float)(gs.hRunImbSum / gs.hRunN);
  if (!counted || fault) { gs.statusDirty = true; return; }

  gs.hLastAvg = avg;
  if (gs.hLearnN < HEALTH_LEARN_RUNS) {                       // still learning: running average
    int k = gs.hLearnN;
    gs.hBase = (gs.hBase * k + avg) / (k + 1);
    for (int i = 0; i < n; i++) gs.hBasePh[i] = (gs.hBasePh[i] * k + (float)(gs.hRunPhSum[i] / gs.hRunN)) / (k + 1);
    gs.hLearnN++;
    Serial.printf("[HLTH] Baseline %.2f A (%d/%d runs)\n", gs.hBase, gs.hLearnN, HEALTH_LEARN_RUNS);
  }
  if (gs.hHistN == HEALTH_DRIFT_RUNS) {
    memmove(gs.hHist, gs.hHist + 1, sizeof(gs.hHist[0]) * (HEALTH_DRIFT_RUNS - 1));
    gs.hHistN--;
  }
  gs.hHist[gs.hHistN++] = avg;
  gs.hVsBasePct = gs.hBase > 0 ? avg / gs.hBase * 100.0f : -1;
  healthSave();

  float d = driftPct();
  if (d >= HEALTH_DRIFT_SERVICE_PCT)
    raiseAlert(A_DRIFT, "Running current rising (" + String((int)d) + "% of normal), check pump or bearings");
  else if (d >= 0 && d <= HEALTH_DRIFT_WATCH_PCT)
    resolveAlert(A_DRIFT);
  gs.statusDirty = true;
}

// Every control tick: work out motorHealth + reason (cheap, no flash).
void healthEval(unsigned long now) {
  healthSample(now);
  static unsigned long tEval = 0;
  if (tEval && now - tEval < 500UL && !gs.statusDirty) return;   // String work twice a second, not every 10 ms
  tEval = now;
  int st = startsInWindow(now);
  if (st <= HEALTH_STARTS_MAX) resolveAlert(A_SHORT_CYCLE);
  float d = driftPct();

  uint8_t h; String why;
  if (gs.activeAlerts & (1 << A_SINGLE_PHASE)) {
    h = H_SERVICE; why = "A phase was lost and the motor was stopped — check the supply";
  } else if (gs.activeAlerts & (1 << A_IMBALANCE)) {
    h = H_SERVICE; why = "Phase currents unbalanced — check the supply voltage or motor winding";
  } else if (d >= HEALTH_DRIFT_SERVICE_PCT) {
    h = H_SERVICE; why = "Running current rising, check pump or bearings";
  } else if (gs.hImbPct > HEALTH_IMB_WATCH_PCT) {
    h = H_WATCH;   why = "Phase currents slightly unbalanced";
  } else if (d > HEALTH_DRIFT_WATCH_PCT) {
    h = H_WATCH;   why = "Running current rising, check pump or bearings";
  } else if (st > HEALTH_STARTS_MAX) {
    h = H_WATCH;   why = "Motor starting too often";
  } else if (gs.hLearnN < HEALTH_MIN_RUNS) {
    h = H_UNKNOWN; why = "Learning the normal current (" + String(gs.hLearnN) + " of " +
                         String(HEALTH_MIN_RUNS) + " runs)";
  } else {
    h = H_GOOD;    why = "Running normally";
  }
  if (h != gs.health || strcmp(why.c_str(), gs.healthReason) != 0) {
    if (h != gs.health) Serial.printf("[HLTH] %s → %s: %s\n", HEALTH_NAME[gs.health], HEALTH_NAME[h], why.c_str());
    gs.health = h;
    strlcpy(gs.healthReason, why.c_str(), sizeof(gs.healthReason));
    gs.statusDirty = true;
  }
}
