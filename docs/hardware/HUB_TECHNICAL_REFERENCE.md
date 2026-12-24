# Aqua Drops — Hub Technical Reference

Living document: updated every time the hub (or node) changes.
Source of truth for values is `firmware/hub/hub_firmware/hub_config.h`.

| | |
|---|---|
| Firmware version | **2.7.0** (node **1.2.0**, unchanged) — fill timer + LoRa LED |
| Branch | 2.7.0 on `feature/hub-fill-timer-lora-led` (from `main` ab01d42); 2.6.3 is on `main` |
| Last commit | `75e8fae` (safety audit fixes), OTA `c058bf6`, rules `0d95d06` |
| Board | ESP32 DevKit / ESP32-WROOM-32 (not WROVER: GPIO16 + GPIO17 used) |
| Arduino core | esp32 3.3.8 |
| Partition scheme | **Minimal SPIFFS (1.9MB APP with OTA)**, required for OTA |
| Firmware size | 2.7.0: 1,283,663 B = 65 % of the 1,966,080 B app slot (2.6.x: 1,260,615 B) |
| Firebase project | `water-level-moinitoring` (typo is real) |
| Hub account | `hub@aquadrops.com` (password in git-ignored `secrets.h`) |

---

## 1. Hub pin map (ESP32)

| # | GPIO | Part | Purpose / notes |
|---|---|---|---|
| 1 | 18 | RFM95W SCK | LoRa SPI clock |
| 2 | 19 | RFM95W MISO | LoRa SPI |
| 3 | 23 | RFM95W MOSI | LoRa SPI |
| 4 | 5 | RFM95W NSS | Strapping pin, idles high, OK |
| 5 | 14 | RFM95W RST | LoRa reset |
| 6 | 2 | RFM95W DIO0 | Strapping pin: no LED / pull-up on it |
| 7 | 26 | Relay | Motor contactor. 10 kΩ pull-down so it is OFF at boot. Active HIGH |
| 8 | 27 | Buzzer | Active buzzer, HIGH = sound |
| 9 | 33 | Wi-Fi / status LED | Off = booting, slow blink = hotspot setup, fast blink = connecting, solid = online, double blink = motor fault |
| 10 | 0 | BOOT button | Hold 10 s = forget Wi-Fi (setup hotspot) |
| 11 | 16 | Motor push button | To GND, INPUT_PULLUP. Hold 3 s = ON/OFF |
| 12 | 34 | CT1 | Phase L1 (only CT for 1-phase). ADC1 |
| 13 | 35 | CT2 | Phase L2. ADC1 |
| 14 | 32 | CT3 | Phase L3. ADC1 |
| 15 | 25 | UG float 1 (bottom) | Dry = UG tank empty |
| 16 | 13 | UG float 2 (middle) | |
| 17 | 4 | UG float 3 (top) | Wet = UG tank full |
| 18 | 17 | LoRa LED (2.7.0) | HIGH = on, series resistor (330 Ω–1 kΩ) to GND. LOW at boot. 50 ms flash per accepted node DATA packet (good checksum, this hub's ID, paired node); bad frames do not flash. While the motor runs (requested/running) also one 50 ms flash per second. Non-blocking (`uiTick`). Free on WROOM-32 only (WROVER uses GPIO16/17 for PSRAM) |
| — | — | Power LED, relay LED | Hardwired on the PCB, no firmware |

**LoRa module:** CentIoT RFM95W-868S2 (SX1276), powered from 3.3 V. Antenna must be connected before power-on.

**CT circuit (×3):** SCT-013-030 (30 A : 1 V). Bias 10k from 3.3 V + 10k to GND → 1.65 V, 10 µF mid-point to GND. CT → mid-point and → ADC through 1k, Schottky clamps to 3.3 V/GND. Read with 11 dB attenuation, `analogReadMilliVolts()`.

**UG floats (×3):** switch between pin and GND, INPUT_PULLUP, closed = wet (`UG_FLOAT_WET LOW`). Long cable: external 4.7k–10k pull-up to 3.3 V, 1k series, 100 nF to GND. Never 5 V/12 V/230 V on these pins.

Diagrams (kept local, not in git): `docs/hardware/hub_pinout.png`, `docs/hardware/hub_wiring.png`, node: `docs/hardware/node_wiring.png`.

## 2. Tank node — firmware 1.2.0 (`firmware/node/node_firmware`)

| | |
|---|---|
| MCU | ESP8266-12E |
| Radio | RFM95W (same settings as hub) |
| I/O expander | PCF8574 / PCF8574A (I²C 0x20 / 0x38), powered from **3.3 V** |
| Sensors | 4 tank float switches + **1 inlet sensor** |
| Inlet sensor | SS-316 two-pin contact probe, plastic ½" thread, mounted where the pipe drops water into the tank. One pin → PCF8574 input, other pin → GND. Water between the pins = water is coming |

| Part | Connects to |
|---|---|
| PCF8574 SDA / SCL | GPIO 4 / GPIO 5 |
| PCF8574 P0–P3 | Float 1 (bottom) → Float 4 (top), other wire to GND |
| PCF8574 P4 | Inlet probe (2nd probe pin → GND) |
| PCF8574 P5 | Reset button → GND (hold 10 s = wipe pairing, back to new-node mode) |
| PCF8574 P6 | Jumper to GND = **battery mode**; open = mains mode |
| PCF8574 P7 | spare |
| RFM95W SCK / MISO / MOSI / NSS | GPIO 14 / 12 / 13 / 15 |
| RFM95W RST, DIO0 | not connected (module pull-up; radio polled) |
| GPIO 16 → RST | **battery mode only** (deep-sleep wake) |
| Status LED | GPIO 2 (onboard, active LOW) |

Arduino IDE board: "NodeMCU 1.0 (ESP-12E Module)" or "Generic ESP8266 Module". Node ID = low 4 bytes of the ESP8266 MAC. Pairing stored in flash (EEPROM emulation).
The reset button is on the PCF8574 (not GPIO 0) because holding GPIO 0 during a deep-sleep wake would put the ESP8266 into flash mode.

Node behaviour:
- Unpaired: sends DISCOVERY with its ID every ~3 s (+ random 0–0.5 s). LED blinks 1 Hz.
- Owner taps "Node search" in the app → hub scans 30 s → owner adds the node → hub sends PAIR_CMD → node stores hub ID, replies PAIR_ACK, stops discovery. **One node per hub:** the hub keeps one node ID and ignores DATA from any other; pairing a different node replaces the old one (app asks first). 2.6.1: after a successful pair the hub deletes `discovery/{nodeId}`; the app lists only nodes heard in the last 2 min and never the paired one.
- Paired node accepts only its own hub; another hub cannot take it until it is reset.
- **Mains:** DATA every 10 s and at once on any change. Debounce: floats 2 s, inlet 1 s. Waits 0.5 s for the hub's DATA_ACK, up to 3 tries.
- **Battery:** wakes every 20 s, reads (3 reads, majority), sends DATA, deep-sleeps. When the hub's DATA_ACK says the motor is ON, the node **stays awake** and reports like a mains node (instant on change + every 10 s) until the ACK says OFF or 3 reports go unanswered. A sleeping node learns the motor started at its next wake (≤ 20 s), so set the inlet wait ≥ 30 s for battery nodes. After power-on it stays awake 15 min to be found; later unpaired wakes: 30 s awake / 30 s asleep. Reset: hold the button until the LED blinks fast (up to ~30 s). Use a bare module or low-quiescent regulator (NodeMCU USB chip drains a battery).
- Float pattern with an upper float wet and a lower one dry → fault flag. PCF8574 missing → fault flag.
- Node 1.2.0 also sends **which floats are wet** (mask). With a stuck lower float the hub still sees the top float and stops at "full". Float decoding lives in `float_logic.h` (shared with the PC tests).
- **How many floats are fitted cannot be detected:** a float input with nothing connected reads the same as a dry float. Instead the hub (2.5.1) remembers the **highest float it has ever seen wet** since pairing (NVS `hfloat`, survives power cuts, reset on PAIR / UNPAIR) and reports it as `highestFloatSeen`. The app compares it with the levels set in Settings: if the top float the settings need has never been wet after the tank has been full, its wiring should be checked. With node < 1.2.0 (no mask) the level is used instead.
- Serial 115200: STATUS, SEND, WIPE.
- Inlet probe check: tap water may be too weak for the PCF8574's internal pull-up; test, add a transistor stage if needed.

## 3. LoRa link

866 MHz, SF7, BW 125 kHz, CR 4/5, sync word 0xA5, CRC on, TX 17 dBm. Little-endian, last byte = XOR of all previous bytes. `nodeId` = low 4 bytes of node MAC, `hubId` = low 4 bytes of hub MAC.

| Packet | Dir | Layout | Len |
|---|---|---|---|
| DISCOVERY 0x01 | node → hub | type, nodeId[4], fwVersion, xor | 7 |
| PAIR_CMD 0x02 | hub → node | type, nodeId[4], hubId[4], nodeAddr, xor | 11 |
| PAIR_ACK 0x03 | node → hub | type, nodeId[4], hubId[4], xor | 10 |
| DATA 0x04 | node → hub | type, nodeId[4], hubId[4], seq, level 0–4, flags, xor | 13 |
| DATA_ACK 0x05 | hub → node | type, nodeId[4], hubId[4], seq (echo), flags (bit0 motor on), xor | 12 |

DATA flags: bit0 = inlet wet, bit1 = inlet 2 (unused, always 0), bit2 = float fault, bit3 = mask valid, bits4–7 = wet floats (bit4 = float 1 bottom … bit7 = float 4 top; node 1.2.0+). Hubs before 2.5.0 ignore bits 3–7.
Hub radio: RX window set to 1023 symbols (~1 s) by direct register write (`loraLongRxWindow`), so packets are not missed while the control task measures current.
Defined in `firmware/hub/hub_firmware/lora_protocol.h`; `firmware/node/node_firmware/lora_protocol.h` is an identical copy — keep them the same. DATA_ACK added in hub 2.3.0.

## 4. Motor control and protection

Motor states: `idle → requested → running → stopping → cooldown`, any → `fault`.
Modes: `auto`, `manual`, `status_only`.

**Electrician rule (any starter):** the hub relay contact must be wired **in series with the starter's contactor coil / hold circuit** (the "level controller" terminals most starters have), so relay OFF = motor OFF. Never wire it across the starter's ON button: the hub could start the motor but not stop it. Set `startGraceSeconds` to the starter's start time (DOL ~1–2 s, star-delta: the star timer + 1 s).

**Power-on / faults (fw 2.5.0):**
- After every power-on or reboot the motor may not start for **3 min or the cooldown, whichever is longer** (manual and AUTO). A flickering supply cannot cycle the motor.
- A motor fault is saved in flash (`flt`) and **survives a power cut**; the hub boots into `fault` until the owner clears it. Clearing → `cooldown` (rest) → idle. Clearing also resolves leftover fault alerts.

| Rule | Value |
|---|---|
| Current must appear after relay ON | 10 s, else fault |
| Phase missing at start (3-phase) | some phases have current, one none, for 2 s → fault |
| Current must drop after relay OFF | 5 s |
| **Current with relay OFF** | > 5 s (stuck contactor, or started at the starter) → alert `motor_running_relay_off`, fault beeps every 30 s until the current is gone. The hub cannot stop it |
| Max runtime | `maxRunMinutes` (app; default 120, 10–360) → fault |
| Overload | any phase > `alertMotorOverloadAmps` for 3 s. During the first `startGraceSeconds` (default 5, 0–20) only above **3 ×** the setting (inrush / star period; a locked rotor still trips) |
| Phase loss (3-phase) | a phase < 30 % of highest for 2 s → fault, alert **`single_phase`** (2.6.0; was `motor_fault`). Phase missing at start too |
| Imbalance (3-phase) | (max−min)/max > 30 % for 5 s |
| Dry run (current) | baseline = 5 s average after 20 s (later if the start grace is longer); < 60 % of baseline for 5 s. The normal current of runs that ended **tank full** is remembered (`namps`); a run already under 60 % of it is dry from the start → fault |
| **Level not rising** | each float step is timed while running. `noRiseMinutes` 0 = automatic: the hub learns the fill speed (`msppct`, from whole steps) and faults when a step takes > 2 × normal (never < 5 min). Catches a broken/stuck float, closed valve, burst pipe, pump moving no water. Not active until one good run is learned (or set minutes in the app) |
| Current lost | running, all phases ~0 for 5 s |
| Auto start delay | level low for 30 s |
| Start with level not valid | refused (any mode) — without a level the hub cannot see "full" |
| Level invalid while running | **every mode**: 2 min → stop; immediately if the last valid level was one step below full |
| Tank full with a float fault | a wet float at or above the full level (node mask) still counts as full → stop / start refused |
| Node stale | no packet 60 s → `levelValidity` "stale" |
| Node offline alert | after `alertOfflineMinutes`; 1 long beep every 60 s unless `buzzerNodeOffline` is false (2.6.3) |
| **Fill timer (2.7.0, observe only)** | `inletWetSince` = when `inletFlowDetected` went false → true while the motor is on (requested/running) with valid node data. Cleared when the motor stops, faults, node data is not valid, or the inlet has been dry ≥ 1 s (`INLET_WET_GAP_MS`; a shorter gap is ignored; the node already debounces the inlet 1 s). An inlet that is already wet when the motor starts is not timed (no change seen). Never switches the relay |
| **Inlet no-water rule** | motor running, node data valid, inlet dry for `inletWaitSeconds` (app, per site; 0 = off, 10–1800 s) → motor **fault**, alert `dry_run_detected` "No water at inlet … dry run or motor not working". Owner clears. Timer resets when the inlet gets wet or node data is not valid |

**Motor health (2.6.0, `motor_health.ino`) — advice + alerts only, never switches the relay.** Thresholds in `hub_config.h` (`HEALTH_*`).
- **Baseline:** samples count from **30 s after "running"**. A run with ≥ 5 s of such samples that did not end in a fault is a good run. Baseline = average of the **first 5 good runs**, then **frozen** (so slow drift shows). Per phase too (3-phase). NVS `h_base`, `h_ph`, `h_n`, `h_hist`, `h_hn`. Relearn: app command `baseline_reset`, Serial FORGET, CAL, or a change of motorPhases.
- `motorHealth` = **service**: `single_phase` alert active (until the fault is cleared) · imbalance (max−avg)/avg **> 20 % for 10 s** → alert `current_imbalance` (resolves after ≤ 10 % for 60 s while running) · average of the **last 7 good runs ≥ 130 %** of baseline → alert `current_drift` (resolves ≤ 115 %).
- **watch**: imbalance > 10 % · 7-run average > 115 % · **> 6 starts in 1 hour** → alert `short_cycling` (resolves when the hour has ≤ 6).
- **unknown**: fewer than 3 good runs learned (and nothing above). Else **good**.
- Single-phasing and dry run are NOT new rules: the existing trips (phase < 30 % / 2 s; dry run < 60 % / 5 s, alert `dry_run_detected`) are stricter than the asked 20 % / 50 %-20 s and stay as they are. The 30 % imbalance trip also stays.
- **Start surge is not measured:** the CTs give one 100 ms RMS window every 500 ms, so a DOL inrush (~0.1–0.5 s) is caught only by chance and under-read. `peakCurrentAmps` (whole run) may include part of it.

**UG tank (hub floats):** debounce 3 s. **Bottom float dry → empty, always** (even with an impossible pattern): start refused / running motor stopped (`ug_empty`), alert `ug_tank_empty`. Auto restarts only once the middle float is wet again. Impossible pattern with the bottom wet → validity "fault": AUTO waits, manual allowed. UG off → all UG checks skipped. **2.6.1: UG monitoring is active only when `ugTankEnabled` is true AND `sourceType` is `"ug_tank"`** (`ugSourceActive()`); any other source, or no sourceType, = off. The app also writes `ugTankEnabled=false` when the owner saves another source.

**Settings check (hub `sanitizeConfig`, also in the app save):** overload must be 0.5–200 A, level percentages rising 1–100, 0 ≤ min < max ≤ 100, else the previous value is kept. Cooldown at least 2 min. Other values clamped to their range.

**App commands:** expire after 2 min, or if dated > 2 min in the future. Hub clock not set → only `motor_off` runs, others fail with "hub clock not set yet".

**Motor push button (GPIO 16):** hold 3 s. Motor on → stop (any mode), switch to manual, 1 beep. Motor off + manual → start, 1 beep. Auto / status-only → refused, 3 beeps.

**Level stages (app):** no float wet = Empty (red), bottom only = Low, middle = Half, next = High, top = Full.

## 5. Firestore

`devices/{MAC}` (device ID = hub MAC "AA:BB:…").

**Node signal (2.6.1):** status `nodeRssi` (dBm) + `nodeSnr` (dB, 1 decimal) of the last DATA packet, null before the first packet. App rating (`DeviceStatusModel.nodeSignal`): good = RSSI ≥ -90 and SNR ≥ 5; ok = RSSI ≥ -105 and SNR ≥ 0; weak = below; none = not paired or level "stale". SF7/125 kHz limit ≈ -123 dBm / SNR -7.5 dB.

**status/current (hub writes):** waterLevelPercent, levelValidity, motorState, motorStateSince, motorMode, motorRunningSince, motorConfirmedRunning, motorCurrentAmps, ctAmps, motorPhases, cooldownSeconds, faultReason, inletFlowDetected, hubOnline, lastSeenAt, nodeRssi, wifiRssi, nodePaired, scanActive, activeAlertCount, ugTankLevelPercent, ugTankLevelValidity, highestFloatSeen (0–4, 2.5.1), motorHealth, motorHealthReason, currentImbalancePct (3-phase, else null), runCurrentVsBaselinePct (live while running, else last run; null = no baseline), baselineAmps (null until 1 run), baselineAmpsPhases [3] (3-phase, else null), baselineRunsLearned (0–5) — all 2.6.0, inletWetSince (timestamp or null, 2.7.0), fillMinutesPerPercent (learned fill speed `msppct` ÷ 60000, 3 decimals, null until learned, 2.7.0), firmwareVersion, otaState, otaProgress, otaTargetVersion, otaMessage.

**config/settings (app writes, hub polls every 30 s):** operatingMode, motorEnabled, motorPhases, levelPercentages, minLevelPercent, maxLevelPercent, cooldownMinutes, alertLowLevelPct, alertMotorOverloadAmps, alertOfflineMinutes, buzzerNodeOffline (2.6.3, bool, missing = true: false stops only the node-offline beep, the alert is still raised; motor fault and relay-off beeps can't be turned off), ugTankEnabled, ugLevelPercentages [3 ascending, ≤100], inletWaitSeconds (0 = off, 10–1800), maxRunMinutes (10–360, default 120), noRiseMinutes (0 = auto, 5–240), startGraceSeconds (0–20, default 5), configVersion.

**commands/{id}** (`commandType`, `status` pending → succeeded/failed/expired, expire after 120 s):
`motor_on`, `motor_off`, `return_to_auto`, `motor_fault_clear`, `scan_start`, `pair_node` (nodeId), `ota_update`, `baseline_reset` (2.6.0: relearn the motor-health baseline), `link_test_start` (2.6.2: 60 s link check).

**Other subcollections:** alerts, history (every 10 min), motorLogs (startedAt, endedAt, durationSeconds, startedBy, endedBy, startLevel, endLevel, peakCurrentAmps; 2.6.0 adds runAvgAmps + runPeakAmps from 30 s after the start, only for runs ≥ 35 s; 2.7.0 adds waterArrivalSeconds = start ("running" confirmed) → first inlet wet in the run, 0 if wet while starting, and fillSeconds = that moment → run end, so waterArrival + fill = durationSeconds; both null when the inlet never got wet), discovery.

**Alerts seen in the app (2.6.1):** every 30 s (with the config poll) the hub GETs the doc of each alert it holds active. `acknowledged` → its repeating beep (node_offline 60 s, motor_running_relay_off 30 s) stops; the alert stays active. `resolved` while the hub still sees the problem → the hub clears it without writing and stays quiet; if the problem is still there after 30 min (10 min for motor_running_relay_off) it raises a NEW alert doc. If the problem clears in the meantime the wait is cancelled. Never changes the motor or clears a motor fault. Needs rules `alerts: allow get: if isHub()`.

**Link check (2.6.2, `link_test.ino`, command `link_test_start`):** refused (doc state `refused` + reason, command `failed`) with no paired node, while the motor is starting (`requested`) or stopping, or while one runs. Observe only: packets, ACKs and motor logic unchanged. Writes `linkTest/current` state `running` (startedAt, nodeId, windowSeconds) at once, then after 60 s one full replace with state `done`: startedAt, endedAt, nodeId, windowSeconds, reportIntervalSec, packetsHeard, packetsExpected, rssiAvg/Min/Max (dBm), snrAvg/snrMin (dB), noiseFloorDbm, noiseSamples, badFrames, freqErrKhz.
- packetsExpected = round(60 s / interval). Interval: 10 s (mains `DATA_INTERVAL_MS`), or 20 s (battery) when the smallest gap between two packets in the window is ≥ 15 s; the DATA packet does not carry the mode. A mains node also sends on every change, so heard can exceed expected.
- noiseFloorDbm: `LoRa.rssi()` (RegRssiValue) once per second while RegOpMode = RX single and RegModemStat shows no signal/sync/header; median of up to 64 samples, null if fewer than 5.
- badFrames: RxDone + PayloadCrcError seen in RegIrqFlags (read just before `parsePacket()`, which clears them) plus frames whose XOR checksum fails. Corrupt frames cannot be tied to a sender, so neighbours' broken frames count too. Header-CRC failures are not reported by the radio.
- freqErrKhz: average of `LoRa.packetFrequencyError()` over good packets.

**History signal (2.6.2):** every history row adds `nodeRssi` (int dBm) and `nodeSnr` (dB, 1 decimal), null when the node was not heard in the last 60 s. Same write rate. The flash event record grew → `EVQ_MAGIC` 0xE7A3: the first boot after the update recreates the queue file (events not yet uploaded at that moment are lost).

**Alert types:** critical_low_water, motor_auto_start, tank_full, dry_run_detected, node_offline, motor_overload, motor_fault, ug_tank_empty, motor_running_relay_off (2.5.0), single_phase, current_imbalance, current_drift, short_cycling (2.6.0).

**Phone push (Cloud Functions, `functions/`, region asia-south1, needs Blaze):** `onAlertCreated` pushes each new alert to the device owner's `users/{uid}.fcmToken` (Android channel `alerts`, high). Not pushed: `motor_auto_start`, `tank_full`, alerts uploaded > 2 h late. Per-user switches `notifyEnabled` (default true) and `notifyTypes` {alertType: bool} (missing = true). Tokens FCM reports unregistered are deleted. Callable `sendTestNotification` pushes to the caller.

**firmware/latest:** version, url, sha256, size, notes, publishedAt (read: hub, super admin, active owners; write: super admin).

## 6. OTA update

1. Publish: `node scripts/publish_firmware.js hub_firmware.ino.bin <version> --notes "..."` (checks image + version, uploads to Storage or `--url`, writes firmware/latest).
2. Owner taps Update → `ota_update`. Refused while motor runs.
3. Hub reads firmware/latest itself, downloads to the other slot, checks size + SHA-256, only then installs.
4. New image boots on trial: must run ≥ 20 s, control task alive and a Firestore status write OK within 3 min → marked valid.
5. Crash / reset / failed self-test → bootloader rolls back to the old firmware, which reports `rolled_back`.
Motor starts blocked during download/install.

## 7. Offline operation and event storage

All motor control and protection runs in the control task and never needs the network: AUTO start/stop, tank full, dry run (current + inlet + remembered current), level not rising, overload, phase loss/imbalance, max runtime, relay-off current alert, UG empty, motor button, buzzer. Settings, the saved fault and the learned values are in NVS.

Offline record (fw 2.4.0, `evqueue.ino`):
- 2.7.0 made it 8 bytes bigger again (waterArrivalS, fillS; `EVQ_MAGIC` 0xE7A4). Same effect as below.
- 2.6.0 made the record 8 bytes bigger (runAvg, runPeak): the first boot after the update makes a new empty queue file, so events not yet uploaded at that moment are lost (OTA only runs online, when the queue is normally empty).
- Events → RAM ring (64) → **flash queue** (LittleFS on the `spiffs` partition, ~360 events = 35 % of the 128 KB Minimal SPIFFS partition; fw 2.4.0–2.5.1 used 75 %, which LittleFS cannot rewrite in place — "No more free space", events lost — fixed in 2.5.2) every loop pass, online or offline. Survives power cuts. Uploaded oldest-first when online (4 per pass).
- Events: history snapshot (every 10 min; offline unchanged ones skipped but ≥ 1/hour; plus every tank level change and every motor state change), motor log (each run), alert raised, alert resolved.
- Times: events from a boot that later gets NTP time get the exact time. If the hub restarted before ever getting the time, the event uses last known time + uptime and is uploaded with `timeApprox: true`.
- Queue full → oldest not-yet-uploaded events dropped. No flash partition → RAM only (old behaviour).
- Small risk: a power cut between a successful upload and saving the "uploaded" mark can upload one event twice.

## 8. Timing

Status heartbeat 5 s (app marks offline after 45 s) · commands every 3 s · config every 30 s · history every 10 min (also offline) · token refresh 55 min · reconnect after 30 s of failed writes · CT RMS every 0.5 s · scan 30 s · pair 5 tries × 1.5 s · watchdog 30 s.

## 9. Wi-Fi setup

Hotspot `AquaDrops-xxxx`, password `Aquadrops@123`. Wi-Fi connect timeout 30 s. BOOT held 10 s = forget Wi-Fi. Portal closes after 5 min idle if Wi-Fi is saved.

## 10. Serial commands (115200)

STATUS (incl. "Floats: highest seen wet N/4", "Health: …"), HELP, SCAN, PAIR, UNPAIR, MOTOR ON/OFF, MODE AUTO/MANUAL, CLEAR, FORGET (learned current + fill speed + health baseline; also after CAL / PHASES), COOLDOWN, PHASES, AMPS, CAL, LEVEL, UG ON/OFF, BUTTON, OTA, PUSH, REG, CODE, AUTH, RESTART, SIM LEVEL / INLET / AMPS / UG.

## 11. PC logic tests (`firmware/test`)

2.7.0: 257 hub checks, 3076 node checks, all pass (t71–t77: fill timer set / short gap ignored / cleared on stale data, fault and stop / motor log fields / never wet → null / already wet at start / LoRa LED). 2.6.1: 187 hub checks (t61 = UG only for the UG tank source). `bash firmware/test/run_tests.sh` builds the **real** `control.ino`, `ug_tank.ino`, `motor_button.ino` and the node's `float_logic.h` on the PC (LLVM MinGW clang++, Arduino stand-ins in `stub/`) and runs them against a plant model (motor current, overhead tank, UG tank, node). 61 hub scenarios (UG on/off, every protection, power cuts, flicker, stuck contactor, bad settings, commands, button, 24 h day) + node decoding of all 256 float patterns. `-v <test>` prints the hub's Serial log. fw 2.6.0 / node 1.2.0: all pass (181 hub checks incl. motor health t54–t60, 3076 node checks); the 2.5.0 scenarios on 2.4.0 fail 20.
The tests prove the decisions, not the hardware.

## 12. Not yet verified on hardware

**Bench, 2026-12-20 (hub 2.5.2, motor disconnected):** flashed over USB, boots, Wi-Fi via hotspot setup, Firebase sign-in, registered as its real MAC `devices/E0:8C:FE:32:F3:70`, online, flash queue writes without error, power-on wait 600 s.
**Bench, 2026-12-21 (hub 2.6.3 + node 1.2.0, link check):** node powered → status valid, nodeRssi -91, nodeSnr 9.5. `link_test_start` → command succeeded, `linkTest/current` running then done after 60 s: interval 10 s, heard 7 / expected 6, RSSI -92/-92/-91, SNR avg 9.75 min 9.25, noise floor -118 dBm (60 samples), 0 bad frames, freq error 3.61 kHz. History rows carry nodeRssi / nodeSnr (e.g. -91 / 12). Bench distance only, not the real site.
**Bench, 2026-12-21 (hub 2.6.3, USB flash):** boots "v2.6.3", online; `buzzerNodeOffline: false` written to config → hub logged "Applied v15 … node-offline beep off" within 30 s. Silence not yet confirmed by ear (the node_offline alert is raised again 15 min after boot).
**Bench, 2026-12-21 (hub 2.6.2, USB flash, node unpowered, motor disconnected):** boots "v2.6.2", event queue recreated (boot #25, 0 waiting), node 327BAC61 still paired, Wi-Fi, NTP, sign-in, online; `firmwareVersion` 2.6.2 in Firestore. UG on because config is `sourceType: ug_tank` (v14), UG 3/3 floats 100 %. `nodeSnr` / `nodeRssi` null (node off), level stale. Not checked on hardware yet: discovery doc deleted after pairing (the old 327BAC61 doc is from the 2.6.0 pairing), alert silence from the app, link check, history `nodeRssi` / `nodeSnr`.
**Bench, 2026-12-20 (node 1.2.0 + hub 2.6.0):** node flashed by USB, boots "PCF8574 OK, LoRa OK"; paired from the app (pair_node succeeded), DATA reached Firestore (valid level, RSSI about -90 dBm on the bench: check antennas). Commands only reach the hub since the `commands (status, createdAt)` index was added the same day. Hub 2.6.1 compiled + PC tests only, not flashed yet.

**Bench, 2026-12-20 (hub 2.6.0, USB flash, motor disconnected):** boots, signed in, online, status doc has motorHealth "unknown" ("Learning the normal current (0 of 3 runs)") and the other health fields null / 0, flash queue OK, no alerts. OTA not used: Firebase Storage is not enabled (needs Blaze), so `publish_firmware.js` cannot upload; `firmware/latest` does not exist yet.
**Device ID:** taken from the chip with `esp_read_mac` (2.5.2). Before, `WiFi.macAddress()` on core 3.x returned 00:00:00:00:00:00 at boot, so hubs registered as `devices/00:00:00:00:00:00` (delete that leftover doc and its claims code).

**2.7.0 (2026-12-24):** compiled + PC tests only. Not flashed: LoRa LED on GPIO17 (new hardware), fill timer with a real inlet probe, status / motorLogs fields in Firestore.

Compiled only (node 1.2.0 for NodeMCU) and PC logic tests. Not yet tested on real hardware: LoRa link hub ⇄ node (incl. the 1 s RX window), pairing, relay + contactor, real CT readings and calibration, start grace with the real starter, UG floats, motor button, inlet probe, battery deep sleep, flash event queue + power-cut recovery, OTA + rollback, motor health with a real motor (2.6.0), phone push (functions not deployed).
