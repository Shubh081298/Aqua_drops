// ═══════════════════════════════════════════════════════════════════
//  UNDERGROUND (UG) TANK — 3 float switches wired to the hub.
//  Runs in the control task (caller holds g_mx), never uses the network.
//
//  Floats, bottom → top: UG_FLOAT1_PIN, UG_FLOAT2_PIN, UG_FLOAT3_PIN.
//  Level 0 = all dry (empty), 1 = bottom wet, 2 = bottom + middle, 3 = all wet (full).
//  Percent = config ugLevelPercentages[level-1] (default 20 / 50 / 100), 0 when empty.
//  A pattern like "top wet, bottom dry" is impossible → ugTankLevelValidity "fault".
//
//  Only active when the owner turned on UG tank monitoring (config ugTankEnabled):
//   • UG empty (bottom float dry)   → motor refused, a running motor stops (every mode),
//                                     alert "ug_tank_empty". The bottom float alone decides:
//                                     bottom dry = empty even if the pattern is "fault"
//                                     (e.g. middle float stuck wet) — never pump dry.
//   • after that, AUTO waits until the middle float is wet again (UG_RESTART_LEVEL)
//   • UG reading not valid but bottom float wet → AUTO does not start; manual start allowed
//                                     (the CT dry-run check still protects the pump)
// ═══════════════════════════════════════════════════════════════════

void ugBegin() {
  pinMode(UG_FLOAT1_PIN, INPUT_PULLUP);
  pinMode(UG_FLOAT2_PIN, INPUT_PULLUP);
  pinMode(UG_FLOAT3_PIN, INPUT_PULLUP);
}

static uint8_t ugReadPins() {
  uint8_t b = 0;
  if (digitalRead(UG_FLOAT1_PIN) == UG_FLOAT_WET) b |= 1;
  if (digitalRead(UG_FLOAT2_PIN) == UG_FLOAT_WET) b |= 2;
  if (digitalRead(UG_FLOAT3_PIN) == UG_FLOAT_WET) b |= 4;
  return b;
}

// Number of wet floats counted from the bottom up.
static int ugLevelOf(uint8_t bits) {
  int l = 0;
  while (l < 3 && ((bits >> l) & 1)) l++;
  return l;
}

int ugLevelToPercent(int lvl) {
  if (lvl <= 0) return 0;
  return gcfg.ugPct[min(lvl, 3) - 1];
}

void ugUpdate(unsigned long now) {
  // debounce the real floats always (so the reading is ready when SIM UG goes OFF)
  uint8_t raw = ugReadPins();
  if (raw != gs.ugCandidate) {
    gs.ugCandidate = raw;
    gs.ugCandSince = now;
  } else if (now - gs.ugCandSince >= UG_DEBOUNCE_MS && (!gs.ugSettled || raw != gs.ugBits)) {
    gs.ugBits    = raw;
    gs.ugSettled = true;
  }

  const char* v;
  int lvl;
  if (gs.ugSim >= 0) {
    lvl = gs.ugSim;
    v   = "valid";
  } else {
    lvl = ugLevelOf(gs.ugBits);
    bool consistent = (gs.ugBits >> lvl) == 0;   // nothing wet above the first dry float
    v = !gs.ugSettled ? "unknown" : consistent ? "valid" : "fault";
  }
  if (!gcfg.ugEnabled) { v = "unknown"; lvl = 0; }
  // empty = bottom float dry (SIM: level 0), whatever the floats above say
  bool empty = gs.ugSim >= 0 ? lvl == 0 : (gs.ugSettled && !(gs.ugBits & 1));
  gs.ugEmpty = gcfg.ugEnabled && empty;

  int pct = ugLevelToPercent(lvl);
  bool changed = pct != gs.ugPercent || lvl != gs.ugLevel || strcmp(v, gs.ugValidity) != 0;
  if (changed) {
    gs.statusDirty = true;
    if (gcfg.ugEnabled)
      Serial.printf("[UG  ] %d/3 floats wet → %d%% (%s)%s  pattern top-mid-bot %d%d%d\n", lvl, pct, v,
                    gs.ugSim >= 0 ? " [SIM]" : "",
                    (gs.ugBits >> 2) & 1, (gs.ugBits >> 1) & 1, gs.ugBits & 1);
  }
  gs.ugLevel    = lvl;
  gs.ugPercent  = pct;
  gs.ugValidity = v;
}

// UG monitoring is active only for the "UG tank" water source (2.6.1).
bool ugSourceActive(bool ugTankEnabled, const char* sourceType) {
  return ugTankEnabled && sourceType && strcmp(sourceType, "ug_tank") == 0;
}

// Extra start check for the UG tank. "" = no objection.
String ugStartBlock(const char* source) {
  if (!gcfg.ugEnabled) return "";
  bool valid = strcmp(gs.ugValidity, "valid") == 0;
  if (gs.ugEmpty) return "UG tank empty";
  if (strcmp(source, "auto") == 0) {
    if (!valid)       return String("UG tank level ") + gs.ugValidity;
    if (gs.ugLowLock) return "UG tank refilling (waits for the middle float)";
  }
  return "";
}

void ugRules(unsigned long now) {
  (void)now;
  if (!gcfg.ugEnabled) {
    gs.ugLowLock = false;
    resolveAlert(A_UG_EMPTY);
    return;
  }
  if (gs.ugEmpty) {                               // bottom float dry (valid or "fault" pattern)
    if (motorOn()) {
      stopMotor("ug_empty");
      raiseAlert(A_UG_EMPTY, "UG tank empty — motor stopped");
      buzz(BZ_FAULT);
    } else {
      raiseAlert(A_UG_EMPTY, "UG tank empty — motor blocked");
    }
    if (!gs.ugLowLock) {
      gs.ugLowLock = true;
      Serial.printf("[UG  ] Empty → AUTO waits until %d floats are wet\n", UG_RESTART_LEVEL);
    }
  } else if (strcmp(gs.ugValidity, "unknown") != 0) {   // bottom float wet
    resolveAlert(A_UG_EMPTY);
    if (gs.ugLowLock && strcmp(gs.ugValidity, "valid") == 0 && gs.ugLevel >= UG_RESTART_LEVEL) {
      gs.ugLowLock = false;
      Serial.println(F("[UG  ] Refilled → AUTO may start the motor again"));
    }
  }
}
