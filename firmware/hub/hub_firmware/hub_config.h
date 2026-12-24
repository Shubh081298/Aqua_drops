// ═══════════════════════════════════════════════════════════════════
//  Aqua Drops Hub — PINS, LIMITS AND TIMING (edit here only)
// ═══════════════════════════════════════════════════════════════════
#pragma once

#define FW_VERSION         "2.7.0"

// ── Firebase (FB_API_KEY + FB_HUB_PASS live in git-ignored secrets.h) ──
#define FB_PROJECT_ID      "water-level-moinitoring"   // typo is in the real project name
#define FB_HUB_EMAIL       "hub@aquadrops.com"         // must match isHub() in firestore.rules

// ═══════════════════════════════════════════════════════════════════
//  PIN MAP  (ESP32 DevKit / ESP32-WROOM-32)
// ═══════════════════════════════════════════════════════════════════
// LoRa SX1276 (CentIoT RFM95W-868S2, 866 MHz; Ra-02 is pin-compatible)
#define LORA_SCK           18
#define LORA_MISO          19
#define LORA_MOSI          23
#define LORA_NSS           5     // strapping pin (must be HIGH at boot) — Ra-02 NSS idles high, OK
#define LORA_RST           14
#define LORA_DIO0          2     // ⚠ GPIO2 is a strapping pin: must be LOW/floating at boot
                                 //   for flashing. Ra-02 DIO0 is low at reset, so it is fine.
                                 //   Never put an LED/pull-up on GPIO2. Kept as in v2.0.

#define RELAY_PIN          26    // motor contactor relay. Add a 10k pull-down so it is OFF
#define RELAY_ACTIVE_HIGH  true  //   while the ESP32 boots. false = active-LOW relay module.
#define BUZZER_PIN         27    // active buzzer (HIGH = sound). -1 = none
#define STATUS_LED_PIN     33    // status LED. -1 = none
#define RESET_BTN_PIN      0     // BOOT button: hold 10 s = forget Wi-Fi
#define MOTOR_BTN_PIN      16    // local motor push button to GND (INPUT_PULLUP). Hold 3 s = ON/OFF.
                                 //   ⚠ GPIO16 is free on ESP32-WROOM-32 only (WROVER uses it for PSRAM).
#define LORA_LED_PIN       17    // LoRa activity LED (2.7.0), HIGH = on, series resistor to GND.
                                 //   50 ms flash per accepted node DATA packet; flashes while the
                                 //   motor runs. -1 = none. ⚠ Free on WROOM-32 only (WROVER: PSRAM).
                                 //   Power LED + relay LED are hardwired on the PCB (no GPIO).

// Current transformers — ADC1 pins only (ADC2 does not work while Wi-Fi is on)
#define CT1_PIN            34    // phase L1 (also the only CT for 1-phase)
#define CT2_PIN            35    // phase L2
#define CT3_PIN            32    // phase L3
/*  CT hardware, per channel (×3):
 *    SCT-013-030 (30 A : 1 V, built-in burden).
 *    Bias: 10k from 3.3 V + 10k to GND → 1.65 V mid-point, 10 µF from mid-point to GND.
 *    CT one lead → mid-point, other lead → ADC pin through 1k; clamp the ADC pin with
 *    two Schottky diodes to 3.3 V / GND (or a 3.3 V TVS). 1 V RMS = ±1.41 V peak around 1.65 V.
 *    ADC attenuation 11 dB, read with analogReadMilliVolts() (factory-calibrated, linear).
 */
#define CT_AMPS_PER_VOLT   30.0f     // SCT-013-030: 30 A per 1 V RMS

// Underground (UG) tank — 3 float switches wired to the HUB, bottom → top.
// Used only when the owner turns on "UG tank monitoring" (config ugTankEnabled).
#define UG_FLOAT1_PIN      25    // bottom float: dry = UG tank empty → motor blocked / stopped
#define UG_FLOAT2_PIN      13    // middle float
#define UG_FLOAT3_PIN      4     // top float: wet = UG tank full
#define UG_FLOAT_WET       LOW   // level that means "water at this float". Switch between pin
                                 //   and GND with INPUT_PULLUP → closed = LOW. If your floats
                                 //   are open when wet, change this to HIGH.
/*  UG float hardware, per float (×3):
 *    Float switch between the pin and GND. Long cable to the tank → add an external
 *    4.7k–10k pull-up to 3.3 V (the internal one is weak), 1k in series to the pin and
 *    100 nF from the pin to GND. Never feed 5 V / 12 V / 230 V into these pins.
 */

// ═══════════════════════════════════════════════════════════════════
//  LORA RADIO
// ═══════════════════════════════════════════════════════════════════
#define LORA_FREQ_HZ       866E6
#define LORA_SF            7
#define LORA_BW_HZ         125E3
#define LORA_SYNC_WORD     0xA5
#define LORA_TX_POWER_DBM  17

// ═══════════════════════════════════════════════════════════════════
//  MOTOR PROTECTION (all times in ms)
// ═══════════════════════════════════════════════════════════════════
#define CT_RUNNING_A          0.5f      // a phase above this = current present
#define CT_DEADBAND_A         0.15f     // below this the reading is shown as 0
#define MOTOR_CONFIRM_MS      10000UL   // relay on → current must appear within 10 s
#define MOTOR_STOP_MS         5000UL    // relay off → current must drop within 5 s
// Max runtime: config maxRunMinutes (default 120, 10..360) → fault "max runtime".
#define MAX_RUN_DEFAULT_MIN   120
#define MAX_RUN_MIN_MIN       10
#define MAX_RUN_MAX_MIN       360
#define OVERLOAD_MS           3000UL    // any phase > alertMotorOverloadAmps this long → fault
// Start grace: config startGraceSeconds (default 5, 0..20). During the first seconds of a run
// (DOL inrush, star-delta "star" period) overload trips only above START_OVERLOAD_X × the setting.
#define START_GRACE_DEFAULT_S 5
#define START_GRACE_MAX_S     20
#define START_OVERLOAD_X      3.0f
#define START_PHASE_MS        2000UL    // 3-phase start: a phase without current this long → fault
#define PHASE_LOSS_RATIO      0.30f     // 3-phase: a phase < 30 % of the highest → fault
#define PHASE_LOSS_MS         2000UL
#define IMBALANCE_RATIO       0.30f     // 3-phase: (max-min)/max > 30 % ...
#define IMBALANCE_MS          5000UL    //   ... for 5 s → fault
#define DRYRUN_LEARN_MS       20000UL   // learn baseline after 20 s of stable running (later if the start grace is longer)
#define DRYRUN_LEARN_WIN_MS   5000UL    //   ... averaged over 5 s
// The normal current of a good run (one that ended "tank full") is remembered in flash. A new
// run whose current stays under 60 % of it is dry from the start → dry-run fault.
#define DRYRUN_RATIO          0.60f     // current < 60 % of baseline ...
#define DRYRUN_MS             5000UL    //   ... for 5 s → fault "dry run"
#define CURRENT_LOST_MS       5000UL    // running, all phases ~0 for 5 s → fault
#define RELAY_OFF_CURRENT_MS  5000UL    // current with the relay OFF this long → alert (contactor stuck,
                                        //   or the motor was started at the starter by hand)
// Level not rising: config noRiseMinutes (0 = automatic). Automatic: the hub learns how long the
// level takes to rise (ms per %) on good runs; a float step taking > NO_RISE_FACTOR × that → fault.
#define NO_RISE_FACTOR        2
#define NO_RISE_MIN_MS        (5UL * 60UL * 1000UL)   // automatic limit is never below 5 min
#define NO_RISE_MIN_MIN       5
#define NO_RISE_MAX_MIN       240
// Inlet no-water rule: config inletWaitSeconds (set per site in the app, 0 = off).
// Motor running and the inlet probe dry that long → fault "dry run" (owner clears).
#define INLET_WAIT_MIN_S      10
#define INLET_WET_GAP_MS      1000UL    // fill timer (2.7.0): a dry gap shorter than this does not reset
                                        //   inletWetSince (same as the node's INLET_DEBOUNCE_MS)
#define INLET_WAIT_MAX_S      1800
#define AUTO_START_DELAY_MS   30000UL   // auto: level must stay low 30 s before start
#define POWERUP_DELAY_MS      (3UL * 60UL * 1000UL)  // after power-on / reboot: no start for 3 min (or the
                                        //   cooldown if longer) → a flickering supply can't cycle the motor
#define COOLDOWN_MIN_MIN      2         // cooldown setting is never below 2 min
#define LEVEL_INVALID_STOP_MS (2UL * 60UL * 1000UL)  // level not valid 2 min → stop (every mode).
                                        //   One step below "full" → stop as soon as it is not valid.
#define NODE_STALE_MS         60000UL   // no node packet for 60 s → levelValidity "stale"
#define UG_DEBOUNCE_MS        3000UL    // UG floats must hold the same pattern 3 s (waves, splashes)
#define BTN_HOLD_MS           3000UL    // motor button must be held 3 s
#define BTN_DEBOUNCE_MS       50UL
#define UG_RESTART_LEVEL      2         // after a "UG empty" stop, AUTO restarts only once the
                                        //   middle float is wet again (stops on/off cycling)

// ═══════════════════════════════════════════════════════════════════
//  MOTOR HEALTH (motor_health.ino) — advice + alerts only, never stops the motor.
//  Single-phasing and dry run already trip through the protection above.
// ═══════════════════════════════════════════════════════════════════
#define HEALTH_SETTLE_MS         30000UL  // samples count from 30 s after "running" (past any start)
#define HEALTH_MIN_SAMPLES       10       // a run needs ≥ 10 settled samples (5 s) to count
#define HEALTH_LEARN_RUNS        5        // baseline = average of the first 5 good runs, then frozen
#define HEALTH_MIN_RUNS          3        // fewer learned runs → "unknown"
#define HEALTH_DRIFT_RUNS        7        // drift = average of the last 7 good runs vs the baseline
#define HEALTH_DRIFT_WATCH_PCT   115
#define HEALTH_DRIFT_SERVICE_PCT 130      // → "service" + alert current_drift
#define HEALTH_IMB_WATCH_PCT     10.0f    // 3-phase (max - avg) / avg
#define HEALTH_IMB_SERVICE_PCT   20.0f    // → "service" + alert current_imbalance
#define HEALTH_IMB_ALERT_MS      10000UL  //   above 20 % this long while running
#define HEALTH_IMB_CLEAR_MS      60000UL  //   alert resolves after ≤ 10 % this long while running
#define HEALTH_STARTS_MAX        6        // > 6 starts in 1 h → "watch" + alert short_cycling
#define HEALTH_STARTS_WINDOW_MS  (60UL * 60UL * 1000UL)

// ═══════════════════════════════════════════════════════════════════
//  TIMING
// ═══════════════════════════════════════════════════════════════════
#define STATUS_INTERVAL_MS    5000UL    // heartbeat. App marks hub offline after 45 s.
#define STATUS_MIN_GAP_MS     1000UL    // fastest re-push on a change
#define COMMAND_POLL_MS       3000UL
#define CONFIG_POLL_MS        30000UL
// Link check (2.6.2, command link_test_start)
#define LINK_TEST_MS             60000UL
#define LINK_NOISE_MAX           64        // noise samples kept (one per second → 60)
#define LINK_NOISE_PERIOD_MS     1000UL
#define LINK_NOISE_MIN_SAMPLES   5         // fewer → noiseFloorDbm null
#define NODE_MAINS_INTERVAL_MS   10000UL   // node DATA_INTERVAL_MS (mains)
#define NODE_BATTERY_INTERVAL_MS 20000UL   // battery node wake period
#define LINK_BATTERY_GAP_MS      15000UL   // smallest packet gap ≥ this → battery node
// 2.6.1: alert acknowledged/resolved in the app → hub stops beeping for it.
// Resolved while the problem is still there → raised again after this long.
#define ALERT_REARM_MS        (30UL * 60000UL)
#define ALERT_REARM_SAFETY_MS (10UL * 60000UL)   // motor_running_relay_off: hub can't stop it
#define ALERT_MUTE_MS         (30UL * 60000UL)   // acknowledged: renewed at each check (30 s)
#define HISTORY_INTERVAL_MS   (10UL * 60UL * 1000UL)   // level snapshot, online AND offline
#define OFFLINE_HIST_GAP_MS   (60UL * 60UL * 1000UL)   // offline: skip unchanged snapshots, but keep 1 per hour
#define EVQ_FS_SHARE          35        // % of the flash data partition used for the offline event queue.
                                        //   LittleFS rewrites a file from the changed block to its end
                                        //   (copy-on-write), so it needs about the file's size free:
                                        //   75 % gave "No more free space" and lost events (fixed 2.5.2).
                                        //   128 KB partition → ~360 slots.
#define TOKEN_REFRESH_MS      (55UL * 60UL * 1000UL)
#define WRITE_FAIL_RECOVER_MS 30000UL   // no successful write for 30 s → reconnect + new token
#define CMD_EXPIRY_SEC        120L      // command older than 2 min → expired
#define CT_SAMPLE_PERIOD_MS   500UL     // one RMS measurement every 0.5 s
#define CT_WINDOW_MS          100UL     // 5 mains cycles at 50 Hz
#define CT_SAMPLE_US          400UL     // 3 channels per 400 µs → 2.5 kHz per channel
#define SCAN_DURATION_MS      30000UL
#define PAIR_TRIES            5
#define PAIR_RETRY_MS         1500UL
#define WDT_TIMEOUT_S         30
#define LORA_LED_FLASH_MS     50UL      // LoRa LED: one flash per accepted DATA packet
#define LORA_LED_RUN_MS       1000UL    //   motor running: one 50 ms flash every second as well

// ── OTA update (ota.ino) ──
#define OTA_RELEASE_DOC       "firmware/latest"   // written by scripts/publish_firmware.js
#define OTA_VERIFY_MIN_MS     20000UL   // new image must run at least 20 s ...
#define OTA_VERIFY_MS         (3UL * 60UL * 1000UL)   // ... and pass the self-test within 3 min, else rollback

// ── Wi-Fi setup hotspot ──
#define AP_SSID_PREFIX     "AquaDrops-"
#define AP_PASSWORD        "Aquadrops@123"
#define WIFI_CONNECT_MS    30000UL
#define RESET_HOLD_MS      10000UL
#define PORTAL_IDLE_MS     (5UL * 60UL * 1000UL)   // saved Wi-Fi + nobody on hotspot → leave portal
#define NVS_NAMESPACE      "aquadrops"
