// Shared types and prototypes for all tabs of hub_firmware.
#pragma once
#include <Arduino.h>
#include "hub_config.h"

// ── Motor state (names written to Firestore motorState) ─────────────
enum MotorSt : uint8_t { M_IDLE, M_REQUESTED, M_RUNNING, M_STOPPING, M_COOLDOWN, M_FAULT };
static const char* const MOTOR_ST_NAME[] = { "idle", "requested", "running", "stopping", "cooldown", "fault" };

// ── Alert types (names written to Firestore alerts.alertType) ───────
enum AlertType : uint8_t {
  A_LOW_WATER, A_AUTO_START, A_TANK_FULL, A_DRY_RUN, A_NODE_OFFLINE, A_OVERLOAD, A_MOTOR_FAULT,
  A_UG_EMPTY, A_RELAY_OFF_RUN,
  A_SINGLE_PHASE, A_IMBALANCE, A_DRIFT, A_SHORT_CYCLE,      // 2.6.0 motor health (activeAlerts is 16 bits)
  A_COUNT
};
static const char* const ALERT_NAME[A_COUNT] = {
  "critical_low_water", "motor_auto_start", "tank_full", "dry_run_detected",
  "node_offline", "motor_overload", "motor_fault", "ug_tank_empty",
  "motor_running_relay_off", "single_phase", "current_imbalance", "current_drift", "short_cycling"
};
// Motor health (status motorHealth)
enum Health : uint8_t { H_UNKNOWN, H_GOOD, H_WATCH, H_SERVICE };
static const char* const HEALTH_NAME[] = { "unknown", "good", "watch", "service" };

// ── Owner settings: devices/{mac}/config/settings (read-only for hub), cached in NVS ──
struct HubConfig {
  char  operatingMode[12] = "auto";    // auto | manual | status_only
  int   minLevelPercent   = 25;
  int   maxLevelPercent   = 100;
  bool  motorEnabled      = true;
  int   cooldownMinutes   = 10;
  int   levelCount        = 4;
  int   levelPct[5]       = {25, 50, 75, 100, 100};
  int   alertLowLevelPct  = 15;
  float alertOverloadAmps = 10.0f;
  int   alertOfflineMin   = 15;
  int   motorPhases       = 1;         // 1 or 3
  bool  ugEnabled         = false;     // config ugTankEnabled
  bool  beepNodeOffline   = true;      // config buzzerNodeOffline: false = no 60 s beep for node_offline (alert still raised)
  int   ugPct[3]          = {20, 50, 100};   // config ugLevelPercentages (bottom, middle, top float)
  int   inletWaitSec      = 0;         // config inletWaitSeconds: motor on + inlet dry this long → fault. 0 = off
  int   maxRunMinutes     = MAX_RUN_DEFAULT_MIN;    // config maxRunMinutes (10..360)
  int   noRiseMinutes     = 0;         // config noRiseMinutes: 0 = automatic (learned), else 5..240
  int   startGraceSec     = START_GRACE_DEFAULT_S;  // config startGraceSeconds (0..20)
  long  configVersion     = 0;
};

// ── Live state. Shared by the control task and the network loop: lock g_mx. ──
struct HubState {
  // tank / node
  int      level        = 0;        // 0..4 wet float switches
  bool     inlet1       = false, inlet2 = false;
  bool     floatFault   = false;
  bool     maskValid    = false;    // node sends which floats are wet (node fw ≥ 1.2.0)
  uint8_t  floatMask    = 0;        // bit0 = float 1 (bottom) … bit3 = float 4 (top)
  int      lastValidPct = 0;        // last valid level % (near-full check when the node goes quiet)
  uint8_t  highestFloat = 0;        // highest float ever seen wet since pairing (0..4, NVS "hfloat").
                                    //   Status highestFloatSeen: app warns when the levels set > this
  int      simLevel     = -1;       // -1 = use node; 0..4 = SIM LEVEL
  int      simInlet     = -1;       // -1 = use node; 0/1 = SIM INLET
  bool     nodePaired   = false;
  uint32_t nodeId       = 0;
  uint8_t  nodeAddr     = 0;
  bool     haveNodePkt  = false;
  unsigned long lastNodeMs = 0;
  int      nodeRssi     = 0;
  float    nodeSnr      = 0;        // dB, last DATA packet (2.6.1). SF7 needs > -7.5 dB
  int      levelPercent = 0;
  const char* validity  = "unknown"; // valid | stale | unknown

  // underground tank (3 floats on the hub)
  uint8_t  ugBits       = 0;        // debounced float pattern, bit0 = bottom
  uint8_t  ugCandidate  = 0xFF;     // pattern waiting out the debounce
  unsigned long ugCandSince = 0;
  bool     ugSettled    = false;    // first debounced reading done
  int      ugSim        = -1;       // -1 = real floats; 0..3 = SIM UG
  int      ugLevel      = 0;        // 0..3 floats wet (bottom up)
  int      ugPercent    = 0;
  const char* ugValidity = "unknown"; // valid | fault | unknown (also unknown when UG monitoring is off)
  bool     ugLowLock    = false;    // UG ran empty → no AUTO start until UG_RESTART_LEVEL
  bool     ugEmpty      = false;    // UG on and bottom float dry (even if the pattern is "fault")

  // motor
  MotorSt  motor        = M_IDLE;
  bool     autoMode     = true;     // status motorMode: auto | manual
  bool     relayOn      = false;
  unsigned long stateSince     = 0;
  unsigned long motorStartedAt = 0; // millis when "running" was confirmed, 0 = not running
  unsigned long relayOnAt      = 0;
  char     startedBy[8] = "";       // auto | app | serial | button
  int      startLevel   = 0;
  float    peakAmps     = 0;
  char     faultReason[72] = "";
  unsigned long cooldownOverrideMs = 0;   // COOLDOWN <sec> (until reboot); 0 = use config
  unsigned long bootHoldMs = 0;     // power-on wait: the boot cooldown lasts at least this long

  // current sensing
  float    ct[3]        = {0, 0, 0};
  float    ampsMax      = 0;
  int      simAmpsMode  = 0;        // 0 = real CTs, 1 = follow relay, 2 = fixed simA[]
  float    simA[3]      = {0, 0, 0};
  float    cal[3]       = {1, 1, 1};

  // protection timers
  unsigned long overSince = 0, lossSince = 0, imbSince = 0, lostSince = 0;
  float    dryBaseline  = 0;
  unsigned long dryLowSince = 0;
  unsigned long inletDrySince = 0;  // inlet rule: running and no water at the inlet since
  // fill timer (2.7.0). Observe only: never switches the relay.
  unsigned long inletWetSince = 0;  // inlet went dry → wet while the motor runs with valid node data
                                    //   (status inletWetSince). 0 = not wet / not timing
  unsigned long inletGapSince = 0;  // inlet dry since (while inletWetSince is set)
  unsigned long inletFirstWet = 0;  // first time water reached the inlet in this run (motor log)
  bool     inletPrevWet = false;    // last inletFlowDetected value seen by the fill timer
  unsigned long loraFlashAt = 0;    // LoRa LED: last accepted DATA packet (0 = none yet)
  unsigned long relayOffAmpsSince = 0;   // current seen with the relay OFF since
  double   baseSum      = 0;        // dry-run baseline: running sum over the learn window
  uint32_t baseN        = 0;
  float    runBase      = 0;        // normal current learned in THIS run (0 = not yet)
  float    normalAmps   = 0;        // remembered normal current of good runs (NVS "namps")
  uint32_t msPerPct     = 0;        // learned fill speed, ms per level % (NVS "msppct"), 0 = not learned
  int      stepLevel    = -1;       // level-not-rising: level % at the last rise (-1 = not started)
  unsigned long stepSince = 0;
  bool     stepTimed    = false;    // stepSince is the start of a whole step (can be learned)
  unsigned long autoLowSince = 0, invalidSince = 0;

  // motor health (motor_health.ino). Advice only: never switches the relay.
  uint8_t  health       = H_UNKNOWN;
  char     healthReason[72] = "";
  float    hBase        = 0;        // baseline running current (phase average), NVS "h_base"
  float    hBasePh[3]   = {0, 0, 0};//   per phase (3-phase), NVS "h_ph"
  uint8_t  hLearnN      = 0;        // good runs learned into the baseline (0..HEALTH_LEARN_RUNS), NVS "h_n"
  float    hHist[HEALTH_DRIFT_RUNS] = {0};   // run averages of the last good runs, oldest first, NVS "h_hist"
  uint8_t  hHistN       = 0;
  float    hImbPct      = -1;       // (max-avg)/avg %: live while running, else last run; -1 = none
  float    hVsBasePct   = -1;       // running amps / baseline %: live while running, else last run; -1 = none
  float    hLastAvg     = 0;        // average current of the last counted run
  double   hRunSum      = 0;        // this run, settled samples only
  double   hRunPhSum[3] = {0, 0, 0};
  double   hRunImbSum   = 0;
  uint32_t hRunN        = 0;
  float    hRunPeak     = 0;        // highest settled sample this run
  unsigned long hLastSample = 0;
  unsigned long hImbHighSince = 0, hImbOkSince = 0;
  unsigned long hStarts[HEALTH_STARTS_MAX + 1] = {0};   // confirmed starts, oldest first
  uint8_t  hStartsN     = 0;

  // alerts raised by this hub and not yet resolved (bit per AlertType)
  uint16_t activeAlerts = 0;
  // 2.6.1: owner acknowledged/resolved an alert in the app (alertSeenInApp)
  unsigned long alertMuteUntil[A_COUNT] = {};   // repeating beep off until then (0 = not muted)
  unsigned long alertRearmAt[A_COUNT]   = {};   // resolved in app: no new alert of this type before then

  // OTA (ota.ino)
  bool     otaBusy      = false;    // download/install running → motor starts refused
  char     otaState[12] = "";       // "" | downloading | installing | rebooting | verifying | success | failed | rolled_back
  int      otaProgress  = 0;
  char     otaTarget[16] = "";
  char     otaMsg[72]   = "";

  // cloud
  bool     statusDirty  = true;     // push status as soon as possible
  bool     hubOnline    = false;

  // LoRa scan / pair (requested by network loop, done by control task)
  unsigned long scanUntil = 0;
  uint32_t pairNodeId   = 0;
  uint8_t  pairState    = 0;        // 0 none, 1 busy, 2 ok, 3 failed
  uint8_t  pairTries    = 0;
  unsigned long pairNextMs = 0;
};

struct Discovered { uint32_t id; int rssi; uint8_t fw; bool dirty; };
#define MAX_DISCOVERED 8

// ── Offline event ring buffer (uploaded in order when online) ───────
enum EvKind : uint8_t { EV_HISTORY, EV_ALERT_RAISE, EV_ALERT_RESOLVE, EV_MOTOR_LOG };
struct HubEvent {
  EvKind   kind;
  uint8_t  alert;              // AlertType
  time_t   epoch;              // 0 if NTP not synced yet → use ms
  uint32_t ms;
  time_t   epoch2;  uint32_t ms2;   // motor log: start time
  int16_t  level;  int16_t level2;  // level %, motor log: start level
  float    amps;                    // amps, motor log: peak amps
  float    runAvg, runPeak;         // motor log: settled run average / peak (0 = run too short)
  int16_t  nodeRssi;  float nodeSnr;  // history (2.6.2): node signal when recorded
  bool     nodeHeard;                 //   false → nodeRssi/nodeSnr written as null
  int32_t  waterArrivalS, fillS;      // motor log (2.7.0): start → inlet wet, inlet wet → end. -1 = never wet
  bool     inlet;
  uint8_t  motorSt;
  char     validity[8];
  char     text[72];                // alert message / motor log endedBy
  char     text2[8];                // motor log startedBy
};
#define EVENT_RING 64   // short RAM buffer; the loop moves events into flash (evqueue.ino)

// One event as stored in flash (evqueue.ino). Packed, fixed size, CRC-checked.
struct __attribute__((packed)) EvRec {
  uint16_t magic;
  uint8_t  kind, alert;
  uint32_t seq;            // 1, 2, 3 … never reused
  uint32_t epoch;          // real UTC time, 0 = clock not set when recorded
  uint32_t approx;         // best guess when epoch = 0 (last known time + uptime)
  uint32_t ms, ms2;        // millis() when recorded / motor-log start
  uint16_t boot;           // boot counter when recorded
  int16_t  level, level2;
  float    amps;
  float    runAvg, runPeak;  // 2.6.0 (record size changed → queue file recreated once)
  int16_t  nodeRssi;  float nodeSnr;  uint8_t nodeHeard;   // 2.6.2 (size changed again)
  int32_t  waterArrivalS, fillS;                            // 2.7.0 (size changed again)
  uint8_t  inlet, motorSt;
  char     validity[8];
  char     text[72];
  char     text2[8];
  uint16_t crc;
};
extern bool g_evqOk;      // evqueue.ino: flash queue in use (used by earlier tabs)

// ── Link check (link_test.ino, 2.6.2) ──
struct LinkTest {
  bool          active = false, resultReady = false;
  unsigned long startMs = 0, endMs = 0;
  time_t        startEpoch = 0, endEpoch = 0;
  uint32_t      nodeId = 0;
  int           heard = 0, bad = 0;
  long          rssiSum = 0;
  int           rssiMin = 0, rssiMax = 0;
  float         snrSum = 0, snrMin = 0;
  float         ferrSum = 0;  int ferrN = 0;
  unsigned long lastPktMs = 0, minGapMs = 0;
  int16_t       noise[LINK_NOISE_MAX];
  int           noiseN = 0;
  unsigned long lastNoiseMs = 0;
};
extern LinkTest g_link;
void linkTestTick(unsigned long now);

// ── App command time check (control.ino commandCheck) ──
enum CmdVerdict : uint8_t { CMD_RUN, CMD_EXPIRED, CMD_FAILED };

// ── Buzzer / LED ────────────────────────────────────────────────────
enum LedMode : uint8_t { LED_OFF, LED_SETUP, LED_CONNECTING, LED_ONLINE };
enum BuzzPattern : uint8_t { BZ_NONE, BZ_TANK_FULL, BZ_FAULT, BZ_NODE_OFFLINE, BZ_REFUSED, BZ_CHIRP2,
                           BZ_BEEP1, BZ_REFUSED3 };   // motor button: done / refused

// ── Prototypes with default arguments / used across tabs ────────────
bool   firestorePatch(const String& docPath, const String& body, const String& fieldMask = "");
bool   firestoreCreate(const String& collPath, const String& body, String* outName = nullptr);
int    firestoreGet(const String& docPath, String& out);
void   markCommandDone(const String& docName, const char* status, const String& msg = "");
String nowISO();
String epochISO(time_t t);
time_t eventEpoch(time_t epoch, uint32_t ms);
bool   timeSynced();
String jsonEscape(const String& in);
String nodeHex(uint32_t id);
// motor_health.ino
void healthBoot();
void healthReset();
void healthRunStart(unsigned long now);
void healthSample(unsigned long now);
void healthRunEnd(bool fault, HubEvent* log);
void healthEval(unsigned long now);
