// ═══════════════════════════════════════════════════════════════════
//  SERIAL BENCH COMMANDS (115200, "Both NL & CR"). Type HELP.
//  Every fault can be reproduced without the real node or motor.
// ═══════════════════════════════════════════════════════════════════

void handleSerial() {
  String inp = Serial.readStringUntil('\n');
  inp.trim();
  if (inp.isEmpty()) return;
  String c = inp; c.toUpperCase();
  String why;

  if (c == "?" || c == "HELP") { printHelp(); return; }
  if (c == "STATUS")           { printStatus(); return; }
  if (c == "BUTTON" || c == "BTN") { buttonAction(); return; }
  if (c == "OTA")              { Serial.println(); otaPrint(); return; }   // same as a 3 s hold (locks inside)
  if (c == "CODE")             { Serial.printf("[Hub ] Device ID %s  code %s\n", g_deviceMac.c_str(), g_claimCode.c_str()); return; }
  if (c == "AUTH")             { fbAuth(); return; }
  if (c == "REG")              { registerDevice(); return; }
  if (c == "RESTART")          { restartHub("serial"); return; }

  LOCK();
  if (c == "PUSH") {
    gs.statusDirty = true;

  // ── tank level / inlet ──
  } else if (c.startsWith("SIM LEVEL ") || c.startsWith("LEVEL ")) {
    String v = c.substring(c.lastIndexOf(' ') + 1);
    if (v == "OFF") { gs.simLevel = -1; Serial.println(F("[SIM ] Level from node")); }
    else { gs.simLevel = constrain(v.toInt(), 0, 4);
           Serial.printf("[SIM ] Level %d/4 → %d%%\n", gs.simLevel, levelToPercent(gs.simLevel)); }
  } else if (c.startsWith("SIM INLET ")) {
    String v = c.substring(10);
    gs.simInlet = (v == "OFF") ? -1 : (v.toInt() ? 1 : 0);
    Serial.printf("[SIM ] Inlet %s\n", gs.simInlet < 0 ? "from node" : gs.simInlet ? "WET" : "dry");

  } else if (c.startsWith("SIM UG ")) {
    String v = c.substring(7);
    if (v == "OFF") { gs.ugSim = -1; Serial.println(F("[SIM ] UG level from the floats")); }
    else { gs.ugSim = constrain(v.toInt(), 0, 3);
           Serial.printf("[SIM ] UG %d/3 → %d%%\n", gs.ugSim, ugLevelToPercent(gs.ugSim)); }
    if (!gcfg.ugEnabled) Serial.println(F("[SIM ] ⚠ UG monitoring is off in the app (UG ON to test locally)"));
  } else if (c == "UG ON" || c == "UG OFF") {
    gcfg.ugEnabled = (c == "UG ON");
    saveConfigNvs(gcfg);
    Serial.printf("[Cfg ] UG monitoring %s (the app setting overrides this when online)\n", gcfg.ugEnabled ? "on" : "off");

  // ── current ──
  } else if (c.startsWith("SIM AMPS ") || c.startsWith("AMPS ")) {
    String v = c.substring(c.indexOf(' ', c.startsWith("SIM") ? 4 : 0) + 1);
    v.trim();
    if (v == "AUTO")     { gs.simAmpsMode = 1; Serial.println(F("[SIM ] Amps follow the relay (2.4 A after 2 s)")); }
    else if (v == "OFF") { gs.simAmpsMode = 0; Serial.println(F("[SIM ] Amps from real CTs")); }
    else {
      float a[3] = {0, 0, 0};
      int n = sscanf(v.c_str(), "%f %f %f", &a[0], &a[1], &a[2]);
      if (n == 1) a[1] = a[2] = a[0];              // one value = all phases
      for (int i = 0; i < 3; i++) gs.simA[i] = a[i];
      gs.simAmpsMode = 2;
      Serial.printf("[SIM ] Amps L1=%.2f L2=%.2f L3=%.2f\n", a[0], a[1], a[2]);
    }
  } else if (c.startsWith("CAL ")) {
    int n = 0; float amps = 0;
    if (sscanf(c.c_str() + 4, "%d %f", &n, &amps) == 2) {
      why = ctCalibrate(n, amps);
      if (why.isEmpty()) { Serial.printf("[CT  ] CT%d factor %.4f saved\n", n, gs.cal[n - 1]); forgetLearned(); }
    } else why = "usage: CAL <1-3> <realAmps>";
  } else if (c.startsWith("PHASES ")) {
    gcfg.motorPhases = (c.substring(7).toInt() == 3) ? 3 : 1;
    saveConfigNvs(gcfg);
    forgetLearned();
    Serial.printf("[Cfg ] motorPhases=%d (the app setting overrides this when online)\n", gcfg.motorPhases);

  // ── motor ──
  } else if (c == "MOTOR ON") {
    why = startMotor("serial"); if (why.isEmpty()) gs.autoMode = false;
  } else if (c == "MOTOR OFF") {
    why = stopMotor("serial"); gs.autoMode = false;
  } else if (c == "MODE AUTO") {
    gs.autoMode = true;  Serial.println(F("[MOT ] Mode auto"));
  } else if (c == "MODE MANUAL") {
    gs.autoMode = false; Serial.println(F("[MOT ] Mode manual"));
  } else if (c.startsWith("COOLDOWN ")) {
    gs.cooldownOverrideMs = (unsigned long)max(1L, c.substring(9).toInt()) * 1000UL;
    Serial.printf("[MOT ] Cooldown %lu s (until reboot)\n", gs.cooldownOverrideMs / 1000UL);
  } else if (c == "CLEAR") {
    if (gs.motor != M_FAULT) Serial.println(F("[MOT ] No motor fault (fault alerts resolved)"));
    clearFault();
  } else if (c == "FORGET") {
    forgetLearned();

  // ── node ──
  } else if (c == "SCAN") {
    gs.scanUntil = millis() + SCAN_DURATION_MS; g_discN = 0;
    Serial.println(F("[LoRa] Discovery scan 30 s"));
  } else if (c.startsWith("PAIR ")) {
    uint32_t id = strtoul(c.substring(5).c_str(), nullptr, 16);
    if (!id) why = "usage: PAIR <nodeIdHex>";
    else { gs.pairNodeId = id; gs.pairTries = 0; gs.pairNextMs = 0; gs.pairState = 1; }
  } else if (c == "UNPAIR") {
    resetHighestFloat();
    gs.nodePaired = false; gs.nodeId = 0; gs.haveNodePkt = false;
    savePairedNode();
    Serial.println(F("[LoRa] Node forgotten"));

  } else {
    Serial.printf("[?] Unknown \"%s\" — type HELP\n", inp.c_str());
  }
  gs.statusDirty = true;
  UNLOCK();
  if (!why.isEmpty()) { Serial.printf("[CMD ] ✗ %s\n", why.c_str()); buzz(BZ_REFUSED); }
}

void printStatus() {
  LOCK(); HubState s = gs; HubConfig k = gcfg; int ev = g_evCount; unsigned long cd = cooldownMs(); UNLOCK();
  unsigned long now = millis();
  Serial.println(F("\n──────── HUB STATUS ─────────────────────────"));
  Serial.printf("  Device  : %s  code %s  fw %s\n", g_deviceMac.c_str(), g_claimCode.c_str(), FW_VERSION);
  Serial.printf("  Online  : %s  Wi-Fi %s (%d dBm)  token %s  time %s\n", s.hubOnline ? "YES" : "no",
                WiFi.status() == WL_CONNECTED ? "up" : "down", WiFi.RSSI(),
                g_token.isEmpty() ? "none" : "ok", timeSynced() ? nowISO().c_str() : "not synced");
  Serial.printf("  Tank    : %d%% (%s) raw %d/4%s  inlet %s\n", s.levelPercent, s.validity, s.level,
                s.simLevel >= 0 ? " [SIM]" : "", (s.inlet1 || s.inlet2) ? "WET" : "dry");
  if (k.inletWaitSec > 0) {
    if (s.inletDrySince) Serial.printf("  Inlet   : rule %d s, dry for %lu s\n", k.inletWaitSec, (now - s.inletDrySince) / 1000UL);
    else                 Serial.printf("  Inlet   : rule %d s\n", k.inletWaitSec);
  } else
    Serial.println(F("  Inlet   : rule OFF (set inletWaitSeconds in the app)"));
  Serial.printf("  Protect : max run %d min · no-rise %s · start grace %d s · overload %.1f A · cooldown %d min\n",
                k.maxRunMinutes, k.noRiseMinutes ? (String(k.noRiseMinutes) + " min").c_str() : "auto",
                k.startGraceSec, k.alertOverloadAmps, max(k.cooldownMinutes, COOLDOWN_MIN_MIN));
  Serial.printf("  Floats  : highest seen wet %d/4, settings use %d levels%s\n", s.highestFloat, k.levelCount,
                s.highestFloat < k.levelCount ? "  (top level not seen yet — check wiring if the tank has been full)" : "");
  Serial.printf("  Learned : normal current %s · fill speed %s · float mask %s\n",
                s.normalAmps > 0 ? (String(s.normalAmps, 2) + " A").c_str() : "-",
                s.msPerPct ? (String(s.msPerPct / 1000.0f, 1) + " s/%").c_str() : "-",
                s.maskValid ? (String((s.floatMask >> 3) & 1) + String((s.floatMask >> 2) & 1) +
                               String((s.floatMask >> 1) & 1) + String(s.floatMask & 1) + " (top→bottom)").c_str()
                            : "- (node fw < 1.2.0)");
  Serial.printf("  UG tank : %s  %d%% (%s) %d/3 floats%s%s  pins top-mid-bot %d%d%d\n",
                k.ugEnabled ? "on" : "OFF", s.ugPercent, s.ugValidity, s.ugLevel,
                s.ugSim >= 0 ? " [SIM]" : "", s.ugLowLock ? "  AUTO waits for refill" : "",
                (s.ugBits >> 2) & 1, (s.ugBits >> 1) & 1, s.ugBits & 1);
  Serial.printf("  Node    : %s  last packet %s  RSSI %d dBm  SNR %.1f dB\n",
                s.nodePaired ? nodeHex(s.nodeId).c_str() : "not paired",
                s.haveNodePkt ? (String((now - s.lastNodeMs) / 1000) + " s ago").c_str() : "never", s.nodeRssi, s.nodeSnr);
  Serial.printf("  Motor   : %s  mode %s  relay %s  for %lu s  by %s\n", MOTOR_ST_NAME[s.motor],
                s.autoMode ? "auto" : "manual", s.relayOn ? "ON" : "off", (now - s.stateSince) / 1000, s.startedBy);
  if (s.motor == M_FAULT) Serial.printf("  Fault   : %s  (type CLEAR)\n", s.faultReason);
  Serial.printf("  Current : L1 %.2f  L2 %.2f  L3 %.2f A  (%d-phase, %s)  baseline %.2f\n",
                s.ct[0], s.ct[1], s.ct[2], k.motorPhases,
                s.simAmpsMode == 0 ? "real CT" : s.simAmpsMode == 1 ? "SIM auto" : "SIM fixed", s.dryBaseline);
  Serial.printf("  Cal     : %.4f  %.4f  %.4f\n", s.cal[0], s.cal[1], s.cal[2]);
  Serial.printf("  Health  : %s — %s  · baseline %s (%d/%d runs) · vs baseline %s · imbalance %s\n",
                HEALTH_NAME[s.health], s.healthReason,
                s.hLearnN ? (String(s.hBase, 2) + " A").c_str() : "-", s.hLearnN, HEALTH_LEARN_RUNS,
                s.hVsBasePct >= 0 ? (String((int)s.hVsBasePct) + "%").c_str() : "-",
                s.hImbPct >= 0 ? (String(s.hImbPct, 1) + "%").c_str() : "-");
  Serial.printf("  Config  : %s  min %d%%  max %d%%  enabled %d  cooldown %lu s  low-alert %d%%  overload %.1f A  offline %d min (beep %s)\n",
                k.operatingMode, k.minLevelPercent, k.maxLevelPercent, k.motorEnabled, cd / 1000,
                k.alertLowLevelPct, k.alertOverloadAmps, k.alertOfflineMin, k.beepNodeOffline ? "on" : "off");
  Serial.print(F("  Alerts  : "));
  if (!s.activeAlerts) Serial.print(F("none"));
  for (int i = 0; i < A_COUNT; i++) if (s.activeAlerts & (1 << i)) Serial.printf("%s ", ALERT_NAME[i]);
  Serial.printf("\n  Events  : %d in RAM, %u in flash waiting for upload%s\n", ev, (unsigned)evqPending(),
                g_evqOk ? "" : "  (NO flash queue — lost on power cut)");
  otaPrint();
  Serial.println(F("─────────────────────────────────────────────\n"));
}

void printHelp() {
  Serial.println(F("\n──────── SERIAL COMMANDS ───────────────────────────────────────────"));
  Serial.println(F("  STATUS                 everything at a glance"));
  Serial.println(F("  SIM LEVEL <0-4>|OFF    fake tank level (0 = empty, 4 = all floats wet)"));
  Serial.println(F("  SIM UG <0-3>|OFF       fake UG tank (0 = empty, 3 = all 3 floats wet)"));
  Serial.println(F("  UG ON / UG OFF         UG tank monitoring (app setting wins when online)"));
  Serial.println(F("  SIM INLET 0|1|OFF      fake inlet probe (1 = water entering)"));
  Serial.println(F("  SIM AMPS <a> [b c]     fake current (one value = all phases)"));
  Serial.println(F("  SIM AMPS AUTO|OFF      AUTO: 2.4 A after relay on · OFF: real CTs"));
  Serial.println(F("  MOTOR ON / MOTOR OFF   same rules as the app (switches to manual)"));
  Serial.println(F("  BUTTON                 same as holding the motor button 3 s (GPIO 16)"));
  Serial.println(F("  OTA                    firmware version, OTA partitions, last update result"));
  Serial.println(F("  MODE AUTO / MANUAL     motor mode"));
  Serial.println(F("  COOLDOWN <sec>         shorter cooldown for testing (until reboot)"));
  Serial.println(F("  CLEAR                  clear a motor fault (then cooldown)"));
  Serial.println(F("  FORGET                 forget learned current, fill speed + health baseline"));
  Serial.println(F("  CAL <1-3> <amps>       calibrate a CT against a clamp meter (motor running)"));
  Serial.println(F("  PHASES 1|3             1- or 3-phase (app setting wins when online)"));
  Serial.println(F("  SCAN / PAIR <hex> / UNPAIR   LoRa node discovery and pairing"));
  Serial.println(F("  CODE  PUSH  AUTH  REG  RESTART  HELP"));
  Serial.println(F("──────────────────────────────────────────────────────────────────\n"));
}
