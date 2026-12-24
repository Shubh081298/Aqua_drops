// ═══════════════════════════════════════════════════════════════════
//  PC scenario tests for the hub control logic.
//  Compiles the REAL control.ino + ug_tank.ino + motor_button.ino with
//  small Arduino stand-ins (stub/Arduino.h), a fake clock and a simple
//  plant model (motor current, overhead tank, UG tank, tank node).
//
//  Build + run:  firmware/test/run_tests.sh
//  -DBASELINE builds against the pre-2.5.0 code (bug demo; many FAIL).
// ═══════════════════════════════════════════════════════════════════
#include "Arduino.h"
#include "../hub/hub_firmware/hub_config.h"
#include "../hub/hub_firmware/hub_types.h"
#include "../hub/hub_firmware/lora_protocol.h"
#include <vector>
#include <functional>

// ── stand-in globals ──
unsigned long g_fakeMs = 1000;
int g_pinOut[64];
int g_pinIn[64];
std::string g_log;
bool g_verbose = false;
FakeSerial Serial;
std::map<std::string, std::string> g_nvs;

HubState  gs;
HubConfig gcfg;
#define LOCK()
#define UNLOCK()
HubEvent  g_ev[EVENT_RING];
int       g_evHead = 0, g_evCount = 0;
bool      g_evqOk = false;
volatile LedMode  g_ledMode = LED_ONLINE;
volatile uint32_t g_ctlBeat = 0;
static bool g_synced = true;
bool timeSynced() { return g_synced; }

// functions of other tabs that control.ino references (not used by tests)
void ctBegin() {}
void ctMeasure(float*) {}
void ctApply(const float*) {}
void loraBegin() {}
void loraPoll() {}
void loraService() {}
void checkFactoryReset() {}

// Arduino IDE generates these prototypes automatically
void buzz(uint8_t pattern);
String ugStartBlock(const char* source);
void ugUpdate(unsigned long now);
void ugRules(unsigned long now);
void uiTick(unsigned long now);
void controlTick(unsigned long now);
bool levelValid();
void buttonTick(unsigned long now);
void noteHighestFloat();
void resetHighestFloat();

#include "../hub/hub_firmware/control.ino"
#include "../hub/hub_firmware/ug_tank.ino"
#include "../hub/hub_firmware/motor_button.ino"
#include "../hub/hub_firmware/motor_health.ino"
#include "../hub/hub_firmware/link_test.ino"

// ═══════════════════════════════════════════════════════════════════
//  PLANT MODEL
// ═══════════════════════════════════════════════════════════════════
struct Plant {
  // motor
  float runA      = 6.0f;     // normal running current per phase
  float dryA      = 3.0f;     // current when pumping no water
  float startA    = 6.0f;     // current during startA_ms after the contactor closes
  unsigned long startMs = 0;  // length of the start-current period
  bool  phaseDead[3] = {false, false, false};
  float phaseMul[3]  = {1, 1, 1};   // per-phase current factor (imbalance)
  bool  contactorStuck = false;   // motor keeps running with relay off
  bool  handStarted    = false;   // someone pressed ON at the starter
  bool  trips          = false;   // starter overload relay opened
  // water
  float oht       = 10;       // overhead tank level, physical %
  float fillPerMin = 4;       // % per minute while pumping water
  float ug        = 80;       // UG tank level, physical %
  float ugDrainPerMin = 3;
  bool  sourceDry = false;    // no water at the suction (no UG used)
  float useParMin = 0;        // household use, % per minute
  // floats
  float ohtFloat[4] = {20, 45, 70, 95};     // physical position of OHT floats 1..4
  int   ohtForce[4] = {-1, -1, -1, -1};     // -1 real, 0 stuck dry, 1 stuck wet
  float ugFloat[3]  = {10, 50, 90};
  int   ugForce[3]  = {-1, -1, -1};
  unsigned long inletDelayMs = 8000;        // pipe fill time to the inlet probe
  // node link
  bool  nodeAlive = true;
  unsigned long nodePeriod = 10000;
  // internal
  bool  motorTurning = false;
  unsigned long turnSince = 0, pumpWaterSince = 0;
  bool  pumping = false;
  uint8_t lastSentMask = 0xFF;
  unsigned long lastNode = 0, lastCt = 0, lastPhys = 0;
} P;

static bool relayIsOn() { return g_pinOut[RELAY_PIN] == (RELAY_ACTIVE_HIGH ? HIGH : LOW); }

static bool waterAtSuction() {
  if (P.sourceDry) return false;
  if (gcfg.ugEnabled) return P.ug > 5;     // UG tank feeds the pump
  return true;
}

static uint8_t ohtMask() {
  uint8_t m = 0;
  for (int i = 0; i < 4; i++) {
    bool wet = P.ohtForce[i] >= 0 ? P.ohtForce[i] == 1 : P.oht >= P.ohtFloat[i];
    if (wet) m |= 1 << i;
  }
  return m;
}

static void feedNode(unsigned long now) {
  uint8_t m = ohtMask();
  int lvl = 0; while (lvl < 4 && ((m >> lvl) & 1)) lvl++;
  bool fault = (m >> lvl) != 0;
  bool inlet = P.pumping && now - P.pumpWaterSince >= P.inletDelayMs;
#ifdef BASELINE
  gs.level = lvl; gs.inlet1 = inlet; gs.inlet2 = false; gs.floatFault = fault;
  gs.lastNodeMs = now; gs.haveNodePkt = true;
#else
  uint8_t flags = (inlet ? DATA_FLAG_INLET1 : 0) | (fault ? DATA_FLAG_FAULT : 0) |
                  DATA_FLAG_MASK_VALID | (uint8_t)(m << DATA_FLOAT_SHIFT);
  applyNodeData((uint8_t)lvl, flags, now);
#endif
  P.lastSentMask = m;
}

static void plantStep(unsigned long now) {
  // contactor / motor
  bool turning = (relayIsOn() || P.contactorStuck || P.handStarted) && !P.trips;
  if (turning && !P.motorTurning) P.turnSince = now;
  P.motorTurning = turning;
  bool water = waterAtSuction();
  bool wasPumping = P.pumping;
  P.pumping = turning && water;
  if (P.pumping && !wasPumping) P.pumpWaterSince = now;

  // CT every 500 ms (like ctMeasure + ctApply)
  if (now - P.lastCt >= CT_SAMPLE_PERIOD_MS) {
    P.lastCt = now;
    int n = gcfg.motorPhases == 3 ? 3 : 1;
    for (int i = 0; i < 3; i++) {
      float a = 0;
      if (turning && i < n && !P.phaseDead[i])
        a = ((now - P.turnSince < P.startMs) ? P.startA : (water ? P.runA : P.dryA)) * P.phaseMul[i];
      gs.ct[i] = a < CT_DEADBAND_A ? 0 : a;
    }
    gs.ampsMax = std::max(gs.ct[0], std::max(gs.ct[1], gs.ct[2]));
  }

  // water, once per second
  if (now - P.lastPhys >= 1000) {
    float dt = (now - P.lastPhys) / 60000.0f;
    P.lastPhys = now;
    if (P.pumping) { P.oht += P.fillPerMin * dt; if (gcfg.ugEnabled) P.ug -= P.ugDrainPerMin * dt; }
    P.oht -= P.useParMin * dt;
    P.oht = std::min(110.0f, std::max(0.0f, P.oht));
    P.ug  = std::min(100.0f, std::max(0.0f, P.ug));
  }

  // UG floats → hub pins (LOW = wet)
  const int pins[3] = {UG_FLOAT1_PIN, UG_FLOAT2_PIN, UG_FLOAT3_PIN};
  for (int i = 0; i < 3; i++) {
    bool wet = P.ugForce[i] >= 0 ? P.ugForce[i] == 1 : P.ug >= P.ugFloat[i];
    g_pinIn[pins[i]] = wet ? UG_FLOAT_WET : !UG_FLOAT_WET;
  }

  // node: every nodePeriod and at once on a float change (≈ node debounce ignored)
  if (P.nodeAlive && gs.nodePaired &&
      (now - P.lastNode >= P.nodePeriod || ohtMask() != P.lastSentMask)) {
    P.lastNode = now;
    feedNode(now);
  }
}

static void run(unsigned long ms) {
  unsigned long end = g_fakeMs + ms;
  while (g_fakeMs < end) {
    g_fakeMs += 10;
    plantStep(g_fakeMs);
    controlTick(g_fakeMs);
    buttonTick(g_fakeMs);
    uiTick(g_fakeMs);
  }
}
// run until cond() or timeout; returns ms waited (or -1 on timeout)
static long runUntil(std::function<bool()> cond, unsigned long maxMs) {
  unsigned long t0 = g_fakeMs;
  while (g_fakeMs - t0 < maxMs) {
    g_fakeMs += 10;
    plantStep(g_fakeMs);
    controlTick(g_fakeMs);
    buttonTick(g_fakeMs);
    uiTick(g_fakeMs);
    if (cond()) return (long)(g_fakeMs - t0);
  }
  return -1;
}

// ═══════════════════════════════════════════════════════════════════
//  SETUP / REBOOT
// ═══════════════════════════════════════════════════════════════════
static void boot(bool keepNvs) {
  if (!keepNvs) g_nvs.clear();
  gs = HubState();
  HubConfig keep = gcfg;
  gcfg = keep;
  g_evHead = g_evCount = 0;
  for (int i = 0; i < 64; i++) { g_pinIn[i] = HIGH; g_pinOut[i] = LOW; }
  digitalWrite(RELAY_PIN, RELAY_ACTIVE_HIGH ? LOW : HIGH);
  gs.autoMode   = strcmp(gcfg.operatingMode, "manual") != 0;
  gs.stateSince = millis();
  gs.nodePaired = true; gs.nodeId = 0x1234; gs.nodeAddr = 1;
  Preferences p; p.begin(NVS_NAMESPACE, true);
  gs.activeAlerts = p.getUShort("alerts", 0);
#ifndef BASELINE
  controlBoot();
#endif
  P.lastNode = 0; P.lastSentMask = 0xFF; P.motorTurning = false; P.pumping = false;
}

static void fresh() {
  g_link = LinkTest();
  gcfg = HubConfig();
  P = Plant();
  g_synced = true;
  boot(false);
  g_log.clear();
}

// skip the power-on wait so a test starts from a settled hub
static void settle() {
#ifndef BASELINE
  run(1000);
  if (gs.motor == M_COOLDOWN) { gs.stateSince = millis() - 24UL * 3600000UL; }
#endif
  run(5000);
}

// ═══════════════════════════════════════════════════════════════════
//  TEST FRAMEWORK
// ═══════════════════════════════════════════════════════════════════
static int g_pass = 0, g_fail = 0;
static std::vector<std::string> g_failed;
static const char* g_cur = "";
#define CHECK(cond, what) do { if (cond) { g_pass++; } else { g_fail++; \
  g_failed.push_back(std::string(g_cur) + " — " + what); \
  printf("    FAIL: %s  (motor=%s relay=%d level=%d%% %s)\n", what, MOTOR_ST_NAME[gs.motor], \
         relayIsOn(), gs.levelPercent, gs.validity); } } while (0)
static bool alertOn(AlertType t) { return gs.activeAlerts & (1 << t); }
static bool logHas(const char* s) { return g_log.find(s) != std::string::npos; }
static double mins(long ms) { return ms / 60000.0; }
#define TEST(name) static void name(); struct name##_r { name##_r() { tests().push_back({#name, name}); } } name##_i; static void name()
struct T { const char* n; void (*f)(); };
static std::vector<T>& tests() { static std::vector<T> v; return v; }

static String cmdStart(const char* src) { return startMotor(src); }
static void setManual() { strcpy(gcfg.operatingMode, "manual"); gs.autoMode = false; }

// ═══════════════════════════════════════════════════════════════════
//  SCENARIOS — OVERHEAD TANK (OHT), UG OFF
// ═══════════════════════════════════════════════════════════════════
TEST(t01_auto_fill_cycle_ug_off) {
  fresh(); P.oht = 10; settle();
  long t = runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  CHECK(t > 0, "AUTO starts the motor when the level is low");
  CHECK(t >= 23000, "AUTO waits ~30 s before starting (6 s already spent settling)");
  long f = runUntil([] { return gs.motor == M_STOPPING || gs.motor == M_COOLDOWN; }, 3 * 3600000UL);
  CHECK(f > 0, "motor stops by itself");
  CHECK(logHas("Stop (tank_full)"), "stop reason is tank_full");
  CHECK(!relayIsOn(), "relay is OFF after tank full");
  CHECK(P.oht >= 95 && P.oht < 100, "tank stops at the top float, no overflow");
}

TEST(t02_cooldown_blocks_restart) {
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_COOLDOWN; }, 3 * 3600000UL);
  P.oht = 10;                           // tank drained at once
  run(60000);
  CHECK(gs.motor == M_COOLDOWN, "no restart during the 10 min cooldown");
  long t = runUntil([] { return gs.motor == M_RUNNING; }, 15 * 60000UL);
  CHECK(t > 0, "AUTO restarts after cooldown");
}

TEST(t03_manual_start_tank_full_refused) {
  fresh(); setManual(); P.oht = 98; settle();
  String why = cmdStart("app");
  CHECK(why == "tank full", "manual start refused when tank full");
}

TEST(t04_manual_run_stops_at_full) {
  fresh(); setManual(); P.oht = 50; settle();
  CHECK(cmdStart("app").isEmpty(), "manual start accepted");
  long f = runUntil([] { return !relayIsOn(); }, 3 * 3600000UL);
  CHECK(f > 0 && logHas("Stop (tank_full)"), "manual run also stops at tank full");
}

TEST(t05_status_only_never_starts) {
  fresh(); strcpy(gcfg.operatingMode, "status_only"); P.oht = 5; settle();
  run(120000);
  CHECK(!relayIsOn(), "status-only: motor never starts");
  CHECK(!cmdStart("app").isEmpty(), "status-only: app start refused");
}

TEST(t06_motor_disabled_stops) {
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  gcfg.motorEnabled = false; run(1000);
  CHECK(!relayIsOn(), "motorEnabled=false stops a running motor");
}

// ── node / level problems ──
TEST(t07_node_lost_auto_stops) {
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  P.nodeAlive = false;
  long t = runUntil([] { return !relayIsOn(); }, 10 * 60000UL);
  CHECK(t > 0, "AUTO: node lost while running → motor stops");
  CHECK(t <= 4 * 60000L, "stops within 4 min");
}

TEST(t08_node_lost_manual_stops) {               // point 5
  fresh(); setManual(); P.oht = 30; settle();
  cmdStart("app"); run(15000);
  P.nodeAlive = false;
  long t = runUntil([] { return !relayIsOn(); }, 3 * 3600000UL);
  CHECK(t > 0 && t <= 4 * 60000L, "MANUAL: node lost while running → stops within 4 min (not 2 h)");
}

TEST(t09_start_refused_level_unknown) {          // point 5
  fresh(); setManual(); P.nodeAlive = false; settle();
  run(70000);                                    // node data goes stale
  String why = cmdStart("app");
  CHECK(!why.isEmpty(), "manual start refused while tank level is unknown");
}

TEST(t10_near_full_node_lost_quick_stop) {       // point 14
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  runUntil([] { return gs.levelPercent == 75; }, 3 * 3600000UL);
  P.nodeAlive = false;
  long t = runUntil([] { return !relayIsOn(); }, 10 * 60000UL);
  CHECK(t > 0 && t <= 75000, "node lost one step below full → stop within ~60 s");
  CHECK(P.oht < 100, "no overflow");
}

TEST(t11_stuck_float3_top_wet_stops_at_full) {  // point 6
  fresh(); setManual(); P.oht = 30; P.ohtForce[2] = 0; settle();
  cmdStart("app");
  long t = runUntil([] { return !relayIsOn(); }, 3 * 3600000UL);
  CHECK(t > 0 && logHas("Stop (tank_full)"), "float 3 stuck dry: top float wet → stop as TANK FULL");
  CHECK(P.oht < 100, "no overflow");
  CHECK(!cmdStart("app").isEmpty(), "start refused while the top float is wet (float fault)");
}

TEST(t11b_stuck_float2_stops_within_2min) {      // point 5/6
  fresh(); setManual(); P.oht = 30; P.ohtForce[1] = 0; settle();
  cmdStart("app");
  long t = runUntil([] { return !relayIsOn(); }, 3 * 3600000UL);
  CHECK(t > 0 && logHas("Stop (level_invalid)"), "float 2 stuck dry → float fault → motor stops (manual too)");
  CHECK(P.oht < 100, "no overflow");
}

TEST(t12_broken_top_float_no_overflow_forever) { // point 7
  fresh(); P.oht = 10; P.ohtForce[3] = 0; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);   // learns step time on this run
  long t = runUntil([] { return !relayIsOn(); }, 3 * 3600000UL);
  CHECK(t > 0, "motor stops");
  CHECK(mins(t) < 60, "broken top float: stops well before the 2 h limit (level not rising)");
}

TEST(t13_no_rise_after_learning) {               // point 7 (learned step time)
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_COOLDOWN; }, 3 * 3600000UL);  // good run → learns
  P.oht = 10; P.sourceDry = true; P.dryA = 5.5f;  // dry current close to normal: CT can't tell
  gs.stateSince = millis() - 24UL * 3600000UL;
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  long t = runUntil([] { return gs.motor == M_FAULT; }, 3 * 3600000UL);
  CHECK(t > 0, "dry pump with near-normal current → fault");
  CHECK(mins(t) < 20, "caught by level-not-rising within 2× the learned step time");
}

// ═══════════════════════════════════════════════════════════════════
//  CURRENT (CT) PROTECTION
// ═══════════════════════════════════════════════════════════════════
TEST(t14_no_current_after_start) {
  fresh(); P.oht = 10; P.trips = true; settle();
  long t = runUntil([] { return gs.motor == M_FAULT; }, 120000);
  CHECK(t > 0 && logHas("no current after start"), "no current within 10 s → fault");
}

TEST(t15_phase_missing_at_start_fast) {          // point 4
  fresh(); gcfg.motorPhases = 3; P.oht = 10; P.phaseDead[2] = true; settle();
  runUntil([] { return relayIsOn(); }, 60000);
  long t = runUntil([] { return gs.motor == M_FAULT; }, 20000);
  CHECK(t > 0, "phase missing at start → fault");
  CHECK(t <= 3500, "single-phasing stopped within ~3 s (not 10 s)");
}

TEST(t16_phase_loss_while_running) {
  fresh(); gcfg.motorPhases = 3; P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000); run(30000);
  P.phaseDead[1] = true;
  long t = runUntil([] { return gs.motor == M_FAULT; }, 20000);
  CHECK(t > 0 && t <= 3500 && logHas("phase loss on L2"), "phase loss while running → fault ≤ 3 s");
}

TEST(t17_overload) {
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000); run(30000);
  P.runA = 14;
  long t = runUntil([] { return gs.motor == M_FAULT; }, 20000);
  CHECK(t > 0 && t <= 4500 && alertOn(A_OVERLOAD), "overload > 10 A → fault in ~3 s");
}

TEST(t18_star_delta_start_no_false_trip) {       // point 10
  fresh(); P.oht = 10; P.startA = 13; P.startMs = 4000; settle();   // 4 s start above the 10 A limit
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  run(20000);
  CHECK(gs.motor == M_RUNNING, "4 s start current above the limit does not trip");
}

TEST(t19_locked_rotor_trips) {                   // point 10
  fresh(); P.oht = 10; P.startA = 40; P.startMs = 600000; settle();  // never comes up to speed
  runUntil([] { return relayIsOn(); }, 60000);
  long t = runUntil([] { return gs.motor == M_FAULT; }, 60000);
  CHECK(t > 0 && t <= 9000, "locked rotor (4× limit) still trips within the start grace");
}

TEST(t20_current_lost) {
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000); run(30000);
  P.trips = true;
  long t = runUntil([] { return gs.motor == M_FAULT; }, 20000);
  CHECK(t > 0 && logHas("current lost"), "starter tripped → fault 'current lost'");
}

TEST(t21_dry_run_mid_run) {
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000); run(60000);
  P.sourceDry = true;                            // dryA 3.0 < 60 % of 6.0
  long t = runUntil([] { return gs.motor == M_FAULT; }, 60000);
  CHECK(t > 0 && alertOn(A_DRY_RUN), "water source runs dry mid-run → dry-run fault");
}

TEST(t22_dry_from_start_remembered_baseline) {   // point 8
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_COOLDOWN; }, 3 * 3600000UL);  // good run, ends tank_full
  P.oht = 10; P.sourceDry = true;               // next run is dry from the first second
  gs.stateSince = millis() - 24UL * 3600000UL;
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  long t = runUntil([] { return gs.motor == M_FAULT; }, 3 * 3600000UL);
  CHECK(t > 0 && t <= 60000, "dry from the start → fault within 1 min (remembered normal current)");
}

TEST(t23_inlet_rule) {
  fresh(); gcfg.inletWaitSec = 60; P.oht = 10; P.sourceDry = true; P.dryA = 5.8f; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  long t = runUntil([] { return gs.motor == M_FAULT; }, 600000);
  CHECK(t > 0 && t <= 65000 && logHas("No water at inlet"), "inlet dry 60 s → fault");
}

TEST(t24_inlet_rule_ok_when_water) {
  fresh(); gcfg.inletWaitSec = 30; P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  run(120000);
  CHECK(gs.motor == M_RUNNING, "inlet wet after 8 s → no inlet fault");
}

TEST(t25_max_runtime) {
  fresh(); P.oht = 10; P.fillPerMin = 0.2f; settle();
  // keep the level rising slowly enough that only max runtime can stop it
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  long t = runUntil([] { return gs.motor == M_FAULT; }, 4 * 3600000UL);
  CHECK(t > 0 && (logHas("max runtime") || logHas("not rising")), "very long run → fault (max runtime / no rise)");
}

TEST(t26_max_runtime_setting) {
#ifndef BASELINE
  fresh(); gcfg.maxRunMinutes = 30; gcfg.noRiseMinutes = 0; P.oht = 10; P.fillPerMin = 0.5f; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  long t = runUntil([] { return gs.motor == M_FAULT; }, 4 * 3600000UL);
  CHECK(t > 0 && mins(t) <= 31 && logHas("max runtime 30 min"), "max runtime setting 30 min is used");
#endif
}

// ═══════════════════════════════════════════════════════════════════
//  CONTACTOR / STARTER
// ═══════════════════════════════════════════════════════════════════
TEST(t27_contactor_stuck_alert) {                // point 3
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  P.contactorStuck = true;
  runUntil([] { return gs.motor == M_COOLDOWN || gs.motor == M_IDLE; }, 3 * 3600000UL);
  run(20000);
  CHECK(alertOn(A_MOTOR_FAULT) || logHas("relay is OFF"), "current with relay OFF → alert");
}

TEST(t28_hand_start_at_starter_alert) {          // point 3
  fresh(); P.oht = 60; settle();
  P.handStarted = true; run(15000);
  CHECK(logHas("relay is OFF"), "motor started at the starter (bypassing the hub) → alert");
}

// ═══════════════════════════════════════════════════════════════════
//  FAULTS, POWER CUTS, REBOOTS
// ═══════════════════════════════════════════════════════════════════
TEST(t29_fault_survives_power_cut) {             // point 1
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000); run(60000);
  P.sourceDry = true;
  runUntil([] { return gs.motor == M_FAULT; }, 60000);
  boot(true);                                    // power cut + power back
  run(10UL * 60000UL);
  CHECK(gs.motor == M_FAULT, "after a power cut the hub is still in fault");
  CHECK(!relayIsOn(), "motor did not restart into the same fault");
}

TEST(t30_alert_again_after_reboot_clear) {       // point 1 (stuck alert bit)
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000); run(60000);
  P.sourceDry = true;
  runUntil([] { return gs.motor == M_FAULT; }, 60000);
  boot(true);
  clearFault();
  CHECK(!alertOn(A_DRY_RUN), "clear after reboot resolves the old dry-run alert");
}

TEST(t31_power_flicker_no_rapid_restart) {       // point 2
  fresh(); P.oht = 10; settle();
  int starts = 0;
  for (int i = 0; i < 6; i++) {                  // power drops every ~45 s for 6 cycles
    long t = runUntil([] { return relayIsOn(); }, 45000);
    if (t > 0) starts++;
    boot(true);
  }
  CHECK(starts <= 1, "flickering power: motor does not restart every 30 s");
}

TEST(t32_power_on_delay_then_auto) {             // point 2
  fresh(); P.oht = 10;
  long t = runUntil([] { return relayIsOn(); }, 30 * 60000UL);
  CHECK(t > 0, "AUTO starts after power-on");
  CHECK(t >= 3 * 60000L, "first start waits at least 3 min after power-on");
}

TEST(t33_clear_goes_to_cooldown) {               // point 11
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000); run(30000);
  P.runA = 14; runUntil([] { return gs.motor == M_FAULT; }, 20000);
  P.runA = 6;
  clearFault();
  run(60000);
  CHECK(!relayIsOn(), "after clearing an overload the motor rests (cooldown) first");
}

// ═══════════════════════════════════════════════════════════════════
//  UG TANK
// ═══════════════════════════════════════════════════════════════════
TEST(t34_ug_empty_blocks_start) {
  fresh(); gcfg.ugEnabled = true; P.ug = 5; P.oht = 10; settle();
  run(120000);
  CHECK(!relayIsOn(), "UG empty → AUTO does not start");
  CHECK(alertOn(A_UG_EMPTY), "UG empty alert");
  setManual();
  CHECK(cmdStart("app") == "UG tank empty", "UG empty → manual start refused");
}

TEST(t35_ug_runs_empty_stops_and_waits_middle) {
  fresh(); gcfg.ugEnabled = true; P.ug = 30; P.ugDrainPerMin = 4; P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  long t = runUntil([] { return !relayIsOn(); }, 3 * 3600000UL);
  CHECK(t > 0 && logHas("Stop (ug_empty)"), "UG runs empty → motor stops");
  run(10000);
  gs.stateSince = millis() - 24UL * 3600000UL;   // skip cooldown
  P.ug = 30;                                     // bottom float wet again, middle still dry
  run(120000);
  CHECK(!relayIsOn(), "AUTO waits for the middle float (no on/off cycling)");
  P.ug = 60; run(60000);
  CHECK(relayIsOn(), "middle float wet → AUTO starts again");
}

TEST(t36_ug_fault_bottom_dry_stops) {            // point 9
  fresh(); gcfg.ugEnabled = true; P.ug = 70; P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  P.ugForce[0] = 0;                              // bottom float dry, middle wet → "fault" pattern
  long t = runUntil([] { return !relayIsOn(); }, 60000);
  CHECK(t > 0, "UG bottom float dry (even with an impossible pattern) stops the motor");
}

TEST(t37_ug_fault_bottom_wet_keeps_running) {
  fresh(); gcfg.ugEnabled = true; P.ug = 70; P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  P.ugForce[1] = 0;                              // middle stuck dry, bottom + top wet
  run(30000);
  CHECK(relayIsOn(), "UG pattern fault with bottom wet → water present, keeps running");
}

TEST(t38_ug_off_ignores_floats) {
  fresh(); gcfg.ugEnabled = false; P.oht = 10; settle();
  for (int i = 0; i < 3; i++) P.ugForce[i] = 0;  // UG floats not even wired
  long t = runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  CHECK(t > 0, "UG off: dry UG floats are ignored, AUTO starts");
  CHECK(!alertOn(A_UG_EMPTY), "UG off: no UG alert");
}

TEST(t39_ug_turned_off_clears_lock) {
  fresh(); gcfg.ugEnabled = true; P.ug = 5; P.oht = 10; settle();
  run(10000);
  CHECK(alertOn(A_UG_EMPTY), "UG empty alert raised");
  gcfg.ugEnabled = false; run(1000);
  CHECK(!alertOn(A_UG_EMPTY) && !gs.ugLowLock, "turning UG off clears the alert and the refill lock");
}

// ═══════════════════════════════════════════════════════════════════
//  BUTTON, SETTINGS, COMMANDS
// ═══════════════════════════════════════════════════════════════════
TEST(t40_button_manual_on_off) {
  fresh(); setManual(); P.oht = 30; settle(); gs.autoMode = false;
  g_pinIn[MOTOR_BTN_PIN] = LOW; run(3200); g_pinIn[MOTOR_BTN_PIN] = HIGH; run(500);
  CHECK(relayIsOn(), "button held 3 s in MANUAL → motor ON");
  g_pinIn[MOTOR_BTN_PIN] = LOW; run(3200); g_pinIn[MOTOR_BTN_PIN] = HIGH; run(500);
  CHECK(!relayIsOn(), "button held 3 s again → motor OFF");
}

TEST(t41_button_short_press_ignored) {
  fresh(); setManual(); P.oht = 30; settle(); gs.autoMode = false;
  g_pinIn[MOTOR_BTN_PIN] = LOW; run(1500); g_pinIn[MOTOR_BTN_PIN] = HIGH; run(500);
  CHECK(!relayIsOn(), "button released before 3 s → nothing");
}

TEST(t42_bad_settings_rejected) {                // point 12
#ifndef BASELINE
  HubConfig old = HubConfig(), n = old;
  n.alertOverloadAmps = 0; n.cooldownMinutes = 0; n.minLevelPercent = 80; n.maxLevelPercent = 50;
  n.levelPct[1] = 10;                            // not rising
  sanitizeConfig(n, old);
  CHECK(n.alertOverloadAmps == old.alertOverloadAmps, "overload 0 A ignored (old value kept)");
  CHECK(n.cooldownMinutes >= 2, "cooldown at least 2 min");
  CHECK(n.minLevelPercent == old.minLevelPercent && n.maxLevelPercent == old.maxLevelPercent,
        "min ≥ max ignored");
  CHECK(n.levelPct[1] == old.levelPct[1], "level percentages not rising → ignored");
  HubConfig m = old; m.alertOverloadAmps = 999; sanitizeConfig(m, old);
  CHECK(m.alertOverloadAmps == old.alertOverloadAmps, "overload 999 A ignored");
  HubConfig g = old; g.alertOverloadAmps = 12.5f; g.cooldownMinutes = 5; sanitizeConfig(g, old);
  CHECK(g.alertOverloadAmps == 12.5f && g.cooldownMinutes == 5, "good values accepted");
#endif
}

TEST(t43_command_clock_checks) {                 // point 13
#ifndef BASELINE
  String why;
  CHECK(commandCheck("motor_on", true, 30, why) == CMD_RUN, "fresh command runs");
  CHECK(commandCheck("motor_on", true, 300, why) == CMD_EXPIRED, "5 min old command expires");
  CHECK(commandCheck("motor_on", true, -600, why) == CMD_EXPIRED, "command dated 10 min in the future refused");
  CHECK(commandCheck("motor_on", false, -999999, why) == CMD_FAILED, "no clock → motor_on refused");
  CHECK(commandCheck("motor_off", false, -999999, why) == CMD_RUN, "no clock → motor_off still runs");
#endif
}

TEST(t44_three_level_setting_with_4_floats) {    // point 15 logic part
  fresh(); gcfg.levelCount = 3; gcfg.levelPct[0] = 20; gcfg.levelPct[1] = 50; gcfg.levelPct[2] = 100;
  gcfg.minLevelPercent = 20; gcfg.maxLevelPercent = 100; P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  long t = runUntil([] { return !relayIsOn(); }, 3 * 3600000UL);
  CHECK(t > 0 && P.oht < 100, "3-level setting: stops before overflow");
}

TEST(t45_long_auto_day) {                        // 24 h with household use, no fault expected
  fresh(); P.oht = 60; P.useParMin = 0.15f; settle();
  int starts = 0; bool was = false;
  for (int m = 0; m < 24 * 60; m++) { run(60000); if (relayIsOn() && !was) starts++; was = relayIsOn(); }
  CHECK(gs.motor != M_FAULT, "24 h normal use: no false fault");
  CHECK(starts >= 1 && starts <= 10, "24 h: a sensible number of starts");
  CHECK(P.oht < 100, "24 h: never overflowed");
}

TEST(t46_ug_fault_bottom_dry_blocks_manual) {   // point 9
  fresh(); gcfg.ugEnabled = true; setManual(); P.ug = 70; P.ugForce[0] = 0; P.oht = 30; settle();
  CHECK(cmdStart("app") == "UG tank empty", "UG bottom dry + middle wet → manual start refused");
}

TEST(t47_power_on_wait_blocks_manual) {          // point 2
#ifndef BASELINE
  fresh(); setManual(); P.oht = 30; run(5000);
  String why = cmdStart("app");
  CHECK(why.startsWith("cooldown"), "right after power-on a manual start is refused (cooldown)");
#endif
}

TEST(t48_grace_zero_star_delta_trips) {          // point 10: the setting really matters
#ifndef BASELINE
  fresh(); gcfg.startGraceSec = 0; P.oht = 10; P.startA = 13; P.startMs = 4000; settle();
  runUntil([] { return relayIsOn(); }, 60000);
  long t = runUntil([] { return gs.motor == M_FAULT; }, 20000);
  CHECK(t > 0 && alertOn(A_OVERLOAD), "grace 0 s: a 4 s start above the limit trips (electrician sets grace)");
#endif
}

TEST(t49_bad_run_not_remembered) {               // point 8: only tank_full runs teach the normal current
#ifndef BASELINE
  fresh(); P.oht = 10; settle();
  runUntil([] { return gs.motor == M_RUNNING; }, 60000); run(60000);
  P.nodeAlive = false;
  runUntil([] { return !relayIsOn(); }, 10 * 60000UL);
  CHECK(gs.normalAmps == 0, "a run stopped for another reason does not set the normal current");
#endif
}

TEST(t50_highest_float_seen_tracks_and_persists) {   // floatsFitted → highestFloatSeen
#ifndef BASELINE
  fresh(); P.oht = 10; settle();
  CHECK(gs.highestFloat == 0, "nothing wet yet → highest float seen 0");
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  runUntil([] { return gs.levelPercent == 50; }, 3 * 3600000UL);
  CHECK(gs.highestFloat == 2, "level 50 % → highest float seen 2");
  runUntil([] { return gs.motor == M_COOLDOWN; }, 3 * 3600000UL);
  CHECK(gs.highestFloat == 4, "tank filled → highest float seen 4");
  P.oht = 10; run(30000);
  CHECK(gs.highestFloat == 4, "level falls again → stays 4 (it is a maximum)");
  boot(true);
  CHECK(gs.highestFloat == 4, "kept after a power cut");
  resetHighestFloat();
  CHECK(gs.highestFloat == 0, "new pairing → counting starts again");
#endif
}

TEST(t51_missing_top_float_never_seen) {
#ifndef BASELINE
  fresh(); P.oht = 10; P.ohtForce[3] = 0; settle();     // float 4 not connected (reads dry)
  runUntil([] { return gs.motor == M_RUNNING; }, 60000);
  runUntil([] { return gs.motor == M_FAULT || gs.motor == M_COOLDOWN; }, 3 * 3600000UL);
  CHECK(gs.highestFloat == 3, "top float missing → highest float seen stays 3 (< 4 levels set: app warns)");
#endif
}

TEST(t52_stuck_lower_float_still_counts_top) {
#ifndef BASELINE
  fresh(); setManual(); P.oht = 30; P.ohtForce[2] = 0; settle();   // float 3 stuck dry
  cmdStart("app");
  runUntil([] { return !relayIsOn(); }, 3 * 3600000UL);
  CHECK(gs.highestFloat == 4, "float 3 stuck, top wet → highest float seen 4 (mask, not level)");
#endif
}

TEST(t53_old_node_without_mask_uses_level) {
#ifndef BASELINE
  fresh(); settle();
  applyNodeData(3, 0, millis());                     // node 1.1.0: no mask bits
  CHECK(gs.highestFloat == 3, "old node: level 3 → highest float seen 3");
  applyNodeData(0, DATA_FLAG_FAULT, millis());       // fault without a mask is not counted
  CHECK(gs.highestFloat == 3, "old node fault reading does not change it");
#endif
}

// ═══════════════════════════════════════════════════════════════════
//  MOTOR HEALTH (2.6.0) — advice only; trips stay in motorProtect
// ═══════════════════════════════════════════════════════════════════
// One manual run of runMs after "running", stopped from the app; skips the cooldown first.
static void skipCooldown() {
  if (gs.motor == M_COOLDOWN) gs.stateSince = millis() - 24UL * 3600000UL;
  run(50);
}
static void oneRun(unsigned long runMs, unsigned long idleMs = 0) {
  if (idleMs) run(idleMs);
  skipCooldown();
  CHECK(cmdStart("app").isEmpty(), "health run: start accepted");
  runUntil([] { return gs.motor == M_RUNNING; }, 15000);
  run(runMs);
  stopMotor("app");
  run(6000);
}
static const HubEvent* lastMotorLog() {
  for (int i = g_evCount - 1; i >= 0; i--) {
    const HubEvent& e = g_ev[(g_evHead + i) % EVENT_RING];
    if (e.kind == EV_MOTOR_LOG) return &e;
  }
  return nullptr;
}
static void healthFresh(int phases) {
  fresh(); setManual(); gcfg.motorPhases = phases; P.oht = 30; P.fillPerMin = 0; settle();
}

TEST(t54_baseline_learns_then_freezes) {
  healthFresh(1);
  CHECK(gs.health == H_UNKNOWN, "no runs yet → unknown");
  oneRun(20000);
  CHECK(gs.hLearnN == 0, "run shorter than 30 s + 5 s of samples is not learned");
  const HubEvent* m = lastMotorLog();
  CHECK(m && m->runAvg == 0, "short run: no runAvg in the motor log");
  oneRun(60000); oneRun(60000);
  CHECK(gs.hLearnN == 2 && gs.health == H_UNKNOWN, "2 runs → still unknown");
  oneRun(60000);
  CHECK(gs.hLearnN == 3 && gs.health == H_GOOD, "3 runs → good");
  CHECK(fabs(gs.hBase - 6.0f) < 0.05f, "baseline = normal running current");
  m = lastMotorLog();
  CHECK(m && fabs(m->runAvg - 6.0f) < 0.05f && fabs(m->runPeak - 6.0f) < 0.05f, "motor log has runAvg + runPeak");
  oneRun(60000); oneRun(60000);
  CHECK(gs.hLearnN == HEALTH_LEARN_RUNS, "5 runs learned");
  P.runA = 6.6f; oneRun(60000);
  CHECK(fabs(gs.hBase - 6.0f) < 0.05f, "after 5 runs the baseline is frozen");
  CHECK(fabs(gs.hVsBasePct - 110) < 1, "runCurrentVsBaselinePct = 110 %");
  boot(true);
  CHECK(gs.hLearnN == HEALTH_LEARN_RUNS && fabs(gs.hBase - 6.0f) < 0.05f, "baseline survives a reboot");
  healthReset();
  CHECK(gs.hLearnN == 0 && gs.hBase == 0, "baseline_reset clears it");
  run(1000);
  CHECK(gs.health == H_UNKNOWN, "after reset → unknown");
}

TEST(t55_faulted_run_not_learned) {
  healthFresh(1);
  skipCooldown();
  CHECK(cmdStart("app").isEmpty(), "start");
  runUntil([] { return gs.motor == M_RUNNING; }, 15000);
  run(60000);
  P.runA = 20; run(5000);                            // overload trip (10 A setting)
  CHECK(gs.motor == M_FAULT, "overload trips as before");
  CHECK(gs.hLearnN == 0, "a run that ended in a fault is not learned");
}

TEST(t56_single_phase_trips_and_alerts) {
  healthFresh(3);
  oneRun(60000);
  skipCooldown();
  CHECK(cmdStart("app").isEmpty(), "start");
  runUntil([] { return gs.motor == M_RUNNING; }, 15000); run(40000);
  P.phaseDead[2] = true;
  long t = runUntil([] { return gs.motor == M_FAULT; }, 20000);
  CHECK(t > 0 && t <= 3500, "phase loss still trips within ~3 s");
  CHECK(alertOn(A_SINGLE_PHASE) && !alertOn(A_MOTOR_FAULT), "alert is single_phase");
  run(1000);
  CHECK(gs.health == H_SERVICE, "health = service");
  P.phaseDead[2] = false;
  clearFault(); run(1000);
  CHECK(!alertOn(A_SINGLE_PHASE), "clear fault resolves single_phase");
  CHECK(gs.health != H_SERVICE, "health leaves service after the clear");
}

TEST(t57_imbalance_watch_and_service) {
  healthFresh(3);
  P.phaseMul[2] = 1.2f;                              // 6, 6, 7.2 A → (max-avg)/avg = 12.5 %
  oneRun(60000);
  CHECK(fabs(gs.hImbPct - 12.5f) < 0.5f, "currentImbalancePct = 12.5 %");
  CHECK(gs.health == H_WATCH && !alertOn(A_IMBALANCE), "> 10 % → watch, no alert");
  P.phaseMul[2] = 1.4f;                              // 6, 6, 8.4 → 23.5 %; (max-min)/max 28.6 % < 30 % trip
  skipCooldown();
  CHECK(cmdStart("app").isEmpty(), "start");
  runUntil([] { return gs.motor == M_RUNNING; }, 15000); run(45000);
  CHECK(gs.motor == M_RUNNING, "23 % imbalance does not trip the motor");
  CHECK(alertOn(A_IMBALANCE) && gs.health == H_SERVICE, "> 20 % for 10 s → service + current_imbalance");
  P.phaseMul[2] = 1.0f; run(65000);
  CHECK(!alertOn(A_IMBALANCE), "balanced again for 60 s → alert resolved");
  stopMotor("app"); run(6000);
}

TEST(t58_drift_rolling_average) {
  healthFresh(1);
  for (int i = 0; i < 5; i++) oneRun(40000, 11UL * 60000UL);
  CHECK(gs.health == H_GOOD, "5 runs at 6 A → good");
  P.runA = 7.2f;                                     // 120 %
  for (int i = 0; i < 7; i++) oneRun(40000, 11UL * 60000UL);
  CHECK(gs.health == H_WATCH && !alertOn(A_DRIFT), "7-run average 120 % → watch");
  CHECK(strstr(gs.healthReason, "bearings") != nullptr, "reason mentions pump or bearings");
  P.runA = 8.4f;                                     // 140 %
  for (int i = 0; i < 7; i++) oneRun(40000, 11UL * 60000UL);
  CHECK(gs.health == H_SERVICE && alertOn(A_DRIFT), "7-run average 140 % → service + current_drift");
  P.runA = 6.0f;
  for (int i = 0; i < 7; i++) oneRun(40000, 11UL * 60000UL);
  CHECK(!alertOn(A_DRIFT) && gs.health == H_GOOD, "back to normal → resolved, good");
}

TEST(t59_short_cycling) {
  healthFresh(1);
  for (int i = 0; i < 6; i++) oneRun(5000);
  CHECK(!alertOn(A_SHORT_CYCLE), "6 starts in an hour is fine");
  oneRun(5000);
  CHECK(alertOn(A_SHORT_CYCLE), "7th start within the hour → short_cycling alert");
  CHECK(gs.health == H_WATCH && strstr(gs.healthReason, "too often"), "watch: Motor starting too often");
  run(HEALTH_STARTS_WINDOW_MS);
  CHECK(!alertOn(A_SHORT_CYCLE), "an hour later the alert resolves");
}

TEST(t60_dry_run_unchanged) {
  healthFresh(1);
  for (int i = 0; i < 3; i++) oneRun(60000);
  skipCooldown();
  CHECK(cmdStart("app").isEmpty(), "start");
  runUntil([] { return gs.motor == M_RUNNING; }, 15000); run(40000);
  P.sourceDry = true;
  long t = runUntil([] { return gs.motor == M_FAULT; }, 60000);
  CHECK(t > 0 && alertOn(A_DRY_RUN), "dry run still trips with dry_run_detected");
  CHECK(gs.hLearnN == 3, "the dry run is not learned");
}

TEST(t61_ug_only_for_ug_tank_source) {          // 2.6.1: config rule in pollConfig
  CHECK(ugSourceActive(true, "ug_tank"), "UG on + source ug_tank → active");
  CHECK(!ugSourceActive(false, "ug_tank"), "UG off → inactive");
  CHECK(!ugSourceActive(true, "municipal"), "UG on + municipal → inactive");
  CHECK(!ugSourceActive(true, "open_well"), "UG on + open_well → inactive");
  CHECK(!ugSourceActive(true, nullptr), "no source → inactive");
  // inactive UG never blocks the motor, even with an empty UG tank
  fresh(); gcfg.ugEnabled = ugSourceActive(true, "borewell"); P.ug = 5; P.oht = 10; settle();
  CHECK(ugStartBlock("auto").isEmpty() && !gs.ugEmpty, "empty UG floats ignored for a borewell source");
}

static bool buzzedDuring(unsigned long ms) {
  bool any = false;
  for (unsigned long t = 0; t < ms; t += 100) { run(100); if (g_pinOut[BUZZER_PIN] == HIGH) any = true; }
  return any;
}

TEST(t62_app_ack_mutes_node_offline_beep) {     // 2.6.1
  fresh(); P.oht = 50; settle();
  P.nodeAlive = false;
  runUntil([] { return alertOn(A_NODE_OFFLINE); }, 20 * 60000);
  CHECK(alertOn(A_NODE_OFFLINE), "node silent 15 min → node_offline");
  CHECK(buzzedDuring(70000), "beeps while the alert is active");
  alertSeenInApp(A_NODE_OFFLINE, false, millis());          // acknowledged in the app
  CHECK(alertOn(A_NODE_OFFLINE), "acknowledged: alert stays active");
  run(3000);
  CHECK(!buzzedDuring(5 * 60000), "acknowledged: no more beeps");
  P.nodeAlive = true;
  runUntil([] { return !alertOn(A_NODE_OFFLINE); }, 60000);
  CHECK(!alertOn(A_NODE_OFFLINE) && gs.alertMuteUntil[A_NODE_OFFLINE] == 0, "node back → resolved, mute cleared");
}

TEST(t63_app_resolve_quiet_then_rearm) {         // 2.6.1
  fresh(); P.oht = 50; settle();
  P.nodeAlive = false;
  runUntil([] { return alertOn(A_NODE_OFFLINE); }, 20 * 60000);
  int before = g_evCount;
  alertSeenInApp(A_NODE_OFFLINE, true, millis());           // resolved in the app, node still off
  CHECK(!alertOn(A_NODE_OFFLINE), "resolved in app → alert cleared on the hub");
  CHECK(g_evCount == before, "no resolve written by the hub (the app already did)");
  run(3000);                                                 // a beep already playing ends
  CHECK(!buzzedDuring(20 * 60000), "quiet for 20 min although the node is still off");
  CHECK(!alertOn(A_NODE_OFFLINE), "not raised again before 30 min");
  runUntil([] { return alertOn(A_NODE_OFFLINE); }, 11 * 60000);
  CHECK(alertOn(A_NODE_OFFLINE), "still off after 30 min → raised again (new alert)");
}

TEST(t64_app_resolve_then_problem_clears_rearms_at_once) {
  fresh(); P.oht = 50; settle();
  P.nodeAlive = false;
  runUntil([] { return alertOn(A_NODE_OFFLINE); }, 20 * 60000);
  alertSeenInApp(A_NODE_OFFLINE, true, millis());
  P.nodeAlive = true; run(30000);
  CHECK(gs.alertRearmAt[A_NODE_OFFLINE] == 0, "node back → the wait is cleared");
  P.nodeAlive = false;
  long t = runUntil([] { return alertOn(A_NODE_OFFLINE); }, 20 * 60000);
  CHECK(t > 0 && t < 17 * 60000, "next outage alerts after the normal 15 min, not 30");
}

TEST(t65_app_resolve_never_clears_motor_fault) {
  fresh(); P.oht = 10; settle(); P.trips = true;           // overload relay tripped: no current
  setManual(); skipCooldown();
  CHECK(cmdStart("app").isEmpty(), "start");
  runUntil([] { return gs.motor == M_FAULT; }, 120000);
  CHECK(gs.motor == M_FAULT, "no current after start → fault");
  for (int t = 0; t < A_COUNT; t++) alertSeenInApp((AlertType)t, true, millis());
  run(60000);
  CHECK(gs.motor == M_FAULT && !relayIsOn(), "resolving every alert in the app leaves the fault and relay off");
}

TEST(t66_link_window_math) {                    // 2.6.2 link check
  CHECK(linkExpected(60000, 10000) == 6, "mains: 60 s / 10 s = 6 packets");
  CHECK(linkExpected(60000, 20000) == 3, "battery: 60 s / 20 s = 3 packets");
  CHECK(linkExpected(65000, 10000) == 7 && linkExpected(64000, 10000) == 6, "rounded");
  CHECK(linkInterval(0) == 10000 && linkInterval(10200) == 10000, "gap 10 s (or unknown) → mains 10 s");
  CHECK(linkInterval(20100) == 20000, "gap 20 s → battery 20 s");
}

TEST(t67_link_median_noise) {
  int16_t a[] = {-110, -118, -105, -121, -112};
  CHECK(medianInt(a, 5) == -112, "odd count: middle value");
  CHECK(a[0] == -110 && a[3] == -121, "input left unchanged");
  int16_t b[] = {-100, -110, -120, -130};
  CHECK(medianInt(b, 4) == -115, "even count: mean of the two middle values");
}

TEST(t68_link_counts_observe_only) {
  fresh(); P.oht = 50; settle();
  CHECK(linkTestStart(millis()).isEmpty() && g_link.active, "starts with a paired node, motor idle");
  CHECK(linkTestStart(millis()) == "A link check is already running", "second start refused");
  int before = gs.level;
  run(LINK_TEST_MS + 1000);                     // plant node sends DATA every nodePeriod
  CHECK(!g_link.active && g_link.resultReady, "window ends after 60 s, result ready");
  // the plant model calls applyNodeData, not loraPoll → feed the hooks directly here:
  g_link = LinkTest(); g_link.active = true; g_link.startMs = millis();
  for (int i = 0; i < 6; i++) linkTestPacket(millis() + i * 10000UL, -80 - i, 9.0f - i, 1.2f, true);
  linkTestBad(); linkTestBad();
  for (int i = 0; i < 70; i++) linkTestNoise(millis() + i * 1000UL, -115 + (i % 3));
  CHECK(g_link.heard == 6 && g_link.bad == 2, "6 heard, 2 bad frames");
  CHECK(g_link.rssiMin == -85 && g_link.rssiMax == -80 && g_link.snrMin == 4.0f, "min/max");
  CHECK(linkInterval(g_link.minGapMs) == 10000 && linkExpected(LINK_TEST_MS, 10000) == 6, "6 of 6");
  CHECK(g_link.noiseN == LINK_NOISE_MAX, "noise samples capped");
  CHECK(medianInt(g_link.noise, g_link.noiseN) == -114, "noise floor = median");
  CHECK(gs.level == before && gs.motor == M_IDLE, "control state untouched");
}

TEST(t69_link_refused_while_starting_stopping) {
  fresh(); P.oht = 10; settle(); setManual(); skipCooldown();
  CHECK(cmdStart("app").isEmpty() && gs.motor == M_REQUESTED, "motor starting");
  CHECK(linkTestStart(millis()) == "Motor is starting, try again in a moment", "refused while starting");
  runUntil([] { return gs.motor == M_RUNNING; }, 20000);
  CHECK(linkTestStart(millis()).isEmpty(), "allowed while running");
  g_link.active = false;
  stopMotor("app");
  CHECK(gs.motor == M_STOPPING, "motor stopping");
  CHECK(linkTestStart(millis()) == "Motor is stopping, try again in a moment", "refused while stopping");
  gs.nodePaired = false;
  runUntil([] { return gs.motor != M_STOPPING; }, 20000);
  CHECK(linkTestStart(millis()) == "No tank node paired", "refused without a node");
}

TEST(t70_node_offline_beep_setting) {             // 2.6.3 config buzzerNodeOffline
  fresh(); gcfg.beepNodeOffline = false; P.oht = 50; settle();
  P.nodeAlive = false;
  runUntil([] { return alertOn(A_NODE_OFFLINE); }, 20 * 60000);
  CHECK(alertOn(A_NODE_OFFLINE), "beep off: the alert is still raised");
  CHECK(!buzzedDuring(5 * 60000), "beep off: no node-offline beeps");
  gcfg.beepNodeOffline = true;                              // owner turns it back on
  CHECK(buzzedDuring(70000), "beep on again: beeps within a minute");
  CHECK(HubConfig().beepNodeOffline, "default (field missing) = beep on");
}

// ═══════════════════════════════════════════════════════════════════
//  2.7.0 — FILL TIMER (status inletWetSince, motor log waterArrival/fill) + LORA LED
// ═══════════════════════════════════════════════════════════════════
static void startManualRun() {
  setManual(); settle();
  CHECK(cmdStart("app").isEmpty(), "manual start accepted");
  runUntil([] { return gs.motor == M_RUNNING; }, 15000);
}

TEST(t71_fill_timer_starts_when_water_arrives) {
  fresh(); P.oht = 10; startManualRun();
  CHECK(gs.inletWetSince == 0, "no water yet → inletWetSince not set");
  unsigned long run0 = gs.motorStartedAt;
  long t = runUntil([] { return gs.inletWetSince != 0; }, 60000);
  CHECK(t > 0 && (gs.inlet1 || gs.inlet2), "inlet wet → inletWetSince set");
  CHECK(gs.inletWetSince - run0 >= P.inletDelayMs && gs.inletWetSince - run0 <= P.inletDelayMs + P.nodePeriod + 50,
        "set when the node reports the inlet wet (pipe 8 s + up to one node period)");
  unsigned long wetAt = gs.inletWetSince;
  runUntil([] { return gs.motor == M_STOPPING; }, 3 * 3600000UL);
  const HubEvent* L = lastMotorLog();
  CHECK(L && !strcmp(L->text, "tank_full"), "run ends tank_full");
  if (L) {
    long dur = (long)((L->ms - L->ms2) / 1000UL);
    CHECK(L->waterArrivalS == (int32_t)((wetAt - run0) / 1000UL), "waterArrivalSeconds = start → inlet wet");
    CHECK(std::abs(L->waterArrivalS + L->fillS - dur) <= 1, "waterArrivalSeconds + fillSeconds = durationSeconds");
  }
  run(100);
  CHECK(gs.inletWetSince == 0 && gs.inletFirstWet == 0, "motor stopped → inletWetSince cleared");
}

TEST(t72_fill_timer_short_dry_gap_ignored) {
  fresh(); P.oht = 10; startManualRun();
  runUntil([] { return gs.inletWetSince != 0; }, 60000);
  unsigned long wetAt = gs.inletWetSince, first = gs.inletFirstWet;
  // (the real node sends at once when the inlet changes → feedNode right after the gap)
  gs.simInlet = 0; run(900); gs.simInlet = -1; feedNode(g_fakeMs); run(200);   // 0.9 s dry
  CHECK(gs.inletWetSince == wetAt, "dry gap < 1 s → inletWetSince kept");
  gs.simInlet = 0; run(1100);                                 // 1.1 s dry
  CHECK(gs.inletWetSince == 0, "dry ≥ 1 s → inletWetSince cleared");
  gs.simInlet = -1; feedNode(g_fakeMs); run(50);
  CHECK(gs.inletWetSince > wetAt, "wet again → new inletWetSince");
  CHECK(gs.inletFirstWet == first, "motor log keeps the first arrival");
  CHECK(gs.motor == M_RUNNING, "fill timer never stops the motor");
}

TEST(t73_fill_timer_cleared_when_node_data_not_valid) {
  fresh(); P.oht = 10; startManualRun();
  runUntil([] { return gs.inletWetSince != 0; }, 60000);
  P.nodeAlive = false;
  long t = runUntil([] { return gs.inletWetSince == 0; }, 90000);
  CHECK(t > 0 && strcmp(gs.validity, "valid") != 0, "node data stale → inletWetSince cleared");
  CHECK(motorOn(), "motor itself still follows the existing 2 min rule");
}

TEST(t74_fill_timer_cleared_on_fault_and_logged) {
  fresh(); P.oht = 10; startManualRun();
  runUntil([] { return gs.inletWetSince != 0; }, 60000);
  run(30000);
  P.trips = true;                                             // starter overload opens
  runUntil([] { return gs.motor == M_FAULT; }, 20000);
  const HubEvent* L = lastMotorLog();
  CHECK(L && !strncmp(L->text, "fault", 5) && L->waterArrivalS >= 0 && L->fillS > 0,
        "fault run still logs waterArrival + fill");
  run(50);
  CHECK(gs.inletWetSince == 0, "fault → inletWetSince cleared");
}

TEST(t75_never_wet_logs_null) {
  fresh(); P.oht = 10; P.sourceDry = true; P.dryA = 5.9f; startManualRun();
  run(60000);
  CHECK(gs.inletWetSince == 0, "no water → never set");
  stopMotor("app");
  const HubEvent* L = lastMotorLog();
  CHECK(L && L->waterArrivalS == -1 && L->fillS == -1, "never wet → both null in the motor log");
}

TEST(t76_inlet_wet_before_start_not_timed) {     // spec: only a false → true change starts it
  fresh(); P.oht = 10; gs.simInlet = 1; setManual(); settle();
  cmdStart("app");
  run(30000);
  CHECK(gs.inletWetSince == 0, "inlet already wet at start → no change seen → not set");
}

TEST(t77_lora_led) {
  fresh(); P.oht = 50; settle();
  run(2000);
  CHECK(g_pinOut[LORA_LED_PIN] == LOW, "idle, no packet → LED off");
  gs.loraFlashAt = g_fakeMs | 1;                              // what lora_link does on a good DATA
  run(20);
  CHECK(g_pinOut[LORA_LED_PIN] == HIGH, "accepted DATA → LED on");
  run(60);
  CHECK(g_pinOut[LORA_LED_PIN] == LOW, "off again after 50 ms");
  setManual(); cmdStart("app");
  runUntil([] { return gs.motor == M_RUNNING; }, 15000);
  int highTicks = 0;
  for (int i = 0; i < 300; i++) { run(10); if (g_pinOut[LORA_LED_PIN] == HIGH) highTicks++; }   // 3 s
  CHECK(highTicks == 0, "motor running, no packet → LED stays off (packet-only)");
  gs.loraFlashAt = g_fakeMs | 1; run(20);
  CHECK(g_pinOut[LORA_LED_PIN] == HIGH, "packet while running → flash");
  run(60);
  CHECK(g_pinOut[LORA_LED_PIN] == LOW, "off again after 50 ms");
}

// ═══════════════════════════════════════════════════════════════════
int main(int argc, char** argv) {
  g_verbose = argc > 1 && strcmp(argv[1], "-v") == 0;
  const char* only = (argc > 1 && argv[argc - 1][0] == 't') ? argv[argc - 1] : nullptr;
  printf("Aqua Drops hub logic tests (%s)\n", FW_VERSION);
  for (auto& t : tests()) {
    if (only && strcmp(only, t.n) != 0) continue;
    g_cur = t.n;
    int before = g_fail;
    t.f();
    printf("%s %s\n", g_fail == before ? "PASS" : "FAIL", t.n);
  }
  printf("\n%d checks passed, %d failed\n", g_pass, g_fail);
  return g_fail ? 1 : 0;
}
