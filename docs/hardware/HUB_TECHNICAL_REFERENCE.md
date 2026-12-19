# Aqua Drops — Hub Technical Reference

Living document: updated every time the hub (or node) changes.
Source of truth for values is `firmware/hub/hub_firmware/hub_config.h`.

| | |
|---|---|
| Firmware version | **2.4.0** (node **1.1.0**) |
| Branch | `feature/hub-wifi-provisioning` (merged into `ui/owner-approval-ui`) |
| Last commit | `908f87f` (inlet rule + node), OTA `c058bf6`, rules `0d95d06` |
| Board | ESP32 DevKit / ESP32-WROOM-32 (not WROVER: GPIO16 used) |
| Arduino core | esp32 3.3.8 |
| Partition scheme | **Minimal SPIFFS (1.9MB APP with OTA)**, required for OTA |
| Firmware size | 1,253,335 B = 63 % of the 1,966,080 B app slot |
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
| 9 | 33 | Status LED | |
| 10 | 0 | BOOT button | Hold 10 s = forget Wi-Fi (setup hotspot) |
| 11 | 16 | Motor push button | To GND, INPUT_PULLUP. Hold 3 s = ON/OFF |
| 12 | 34 | CT1 | Phase L1 (only CT for 1-phase). ADC1 |
| 13 | 35 | CT2 | Phase L2. ADC1 |
| 14 | 32 | CT3 | Phase L3. ADC1 |
| 15 | 25 | UG float 1 (bottom) | Dry = UG tank empty |
| 16 | 13 | UG float 2 (middle) | |
| 17 | 4 | UG float 3 (top) | Wet = UG tank full |

**LoRa module:** CentIoT RFM95W-868S2 (SX1276), powered from 3.3 V. Antenna must be connected before power-on.

**CT circuit (×3):** SCT-013-030 (30 A : 1 V). Bias 10k from 3.3 V + 10k to GND → 1.65 V, 10 µF mid-point to GND. CT → mid-point and → ADC through 1k, Schottky clamps to 3.3 V/GND. Read with 11 dB attenuation, `analogReadMilliVolts()`.

**UG floats (×3):** switch between pin and GND, INPUT_PULLUP, closed = wet (`UG_FLOAT_WET LOW`). Long cable: external 4.7k–10k pull-up to 3.3 V, 1k series, 100 nF to GND. Never 5 V/12 V/230 V on these pins.

Diagrams (kept local, not in git): `docs/hardware/hub_pinout.png`, `docs/hardware/hub_wiring.png`, node: `docs/hardware/node_wiring.png`.

## 2. Tank node — firmware 1.1.0 (`firmware/node/node_firmware`)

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
- Owner taps "Node search" in the app → hub scans 30 s → owner adds the node → hub sends PAIR_CMD → node stores hub ID, replies PAIR_ACK, stops discovery.
- Paired node accepts only its own hub; another hub cannot take it until it is reset.
- **Mains:** DATA every 10 s and at once on any change. Debounce: floats 2 s, inlet 1 s. Waits 0.5 s for the hub's DATA_ACK, up to 3 tries.
- **Battery:** wakes every 20 s, reads (3 reads, majority), sends DATA, deep-sleeps. When the hub's DATA_ACK says the motor is ON, the node **stays awake** and reports like a mains node (instant on change + every 10 s) until the ACK says OFF or 3 reports go unanswered. A sleeping node learns the motor started at its next wake (≤ 20 s), so set the inlet wait ≥ 30 s for battery nodes. After power-on it stays awake 15 min to be found; later unpaired wakes: 30 s awake / 30 s asleep. Reset: hold the button until the LED blinks fast (up to ~30 s). Use a bare module or low-quiescent regulator (NodeMCU USB chip drains a battery).
- Float pattern with an upper float wet and a lower one dry → fault flag. PCF8574 missing → fault flag.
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

DATA flags: bit0 = inlet wet, bit1 = inlet 2 (unused, always 0), bit2 = float fault.
Defined in `firmware/hub/hub_firmware/lora_protocol.h`; `firmware/node/node_firmware/lora_protocol.h` is an identical copy — keep them the same. DATA_ACK added in hub 2.3.0.

## 4. Motor control and protection

Motor states: `idle → requested → running → stopping → cooldown`, any → `fault`.
Modes: `auto`, `manual`, `status_only`.

| Rule | Value |
|---|---|
| Current must appear after relay ON | 10 s, else fault |
| Current must drop after relay OFF | 5 s |
| Max runtime | 2 h |
| Overload | any phase > `alertMotorOverloadAmps` for 3 s |
| Phase loss (3-phase) | a phase < 30 % of highest for 2 s |
| Imbalance (3-phase) | (max−min)/max > 30 % for 5 s |
| Dry run (current) | learn baseline after 20 s; < 60 % of baseline for 5 s |
| Current lost | running, all phases ~0 for 5 s |
| Auto start delay | level low for 30 s (also after boot) |
| Level invalid (auto) | 2 min → stop |
| Node stale | no packet 60 s → `levelValidity` "stale" |
| Node offline alert | after `alertOfflineMinutes` |
| **Inlet no-water rule** | motor running, node data valid, inlet dry for `inletWaitSeconds` (app, per site; 0 = off, 10–1800 s) → motor **fault**, alert `dry_run_detected` "No water at inlet … dry run or motor not working". Owner clears. Timer resets when the inlet gets wet or node data is not valid |

**UG tank (hub floats):** debounce 3 s. Bottom dry → start refused / running motor stopped (`ug_empty`), alert `ug_tank_empty`. Auto restarts only once the middle float is wet again. Impossible pattern → validity "fault".

**Motor push button (GPIO 16):** hold 3 s. Motor on → stop (any mode), switch to manual, 1 beep. Motor off + manual → start, 1 beep. Auto / status-only → refused, 3 beeps.

**Level stages (app):** no float wet = Empty (red), bottom only = Low, middle = Half, next = High, top = Full.

## 5. Firestore

`devices/{MAC}` (device ID = hub MAC "AA:BB:…").

**status/current (hub writes):** waterLevelPercent, levelValidity, motorState, motorStateSince, motorMode, motorRunningSince, motorConfirmedRunning, motorCurrentAmps, ctAmps, motorPhases, cooldownSeconds, faultReason, inletFlowDetected, hubOnline, lastSeenAt, nodeRssi, wifiRssi, nodePaired, scanActive, activeAlertCount, ugTankLevelPercent, ugTankLevelValidity, firmwareVersion, otaState, otaProgress, otaTargetVersion, otaMessage.

**config/settings (app writes, hub polls every 30 s):** operatingMode, motorEnabled, motorPhases, levelPercentages, minLevelPercent, maxLevelPercent, cooldownMinutes, alertLowLevelPct, alertMotorOverloadAmps, alertOfflineMinutes, ugTankEnabled, ugLevelPercentages [3 ascending, ≤100], inletWaitSeconds (0 = off, 10–1800), configVersion.

**commands/{id}** (`commandType`, `status` pending → succeeded/failed/expired, expire after 120 s):
`motor_on`, `motor_off`, `return_to_auto`, `motor_fault_clear`, `scan_start`, `pair_node` (nodeId), `ota_update`.

**Other subcollections:** alerts, history (every 10 min), motorLogs, discovery.

**Alert types:** critical_low_water, motor_auto_start, tank_full, dry_run_detected, node_offline, motor_overload, motor_fault, ug_tank_empty.

**firmware/latest:** version, url, sha256, size, notes, publishedAt (read: hub, super admin, active owners; write: super admin).

## 6. OTA update

1. Publish: `node scripts/publish_firmware.js hub_firmware.ino.bin <version> --notes "..."` (checks image + version, uploads to Storage or `--url`, writes firmware/latest).
2. Owner taps Update → `ota_update`. Refused while motor runs.
3. Hub reads firmware/latest itself, downloads to the other slot, checks size + SHA-256, only then installs.
4. New image boots on trial: must run ≥ 20 s, control task alive and a Firestore status write OK within 3 min → marked valid.
5. Crash / reset / failed self-test → bootloader rolls back to the old firmware, which reports `rolled_back`.
Motor starts blocked during download/install.

## 7. Offline operation and event storage

All motor control and protection runs in the control task and never needs the network: AUTO start/stop, tank full, dry run (current + inlet), overload, phase loss/imbalance, max runtime, UG empty, motor button, buzzer. Settings are cached in NVS.

Offline record (fw 2.4.0, `evqueue.ino`):
- Events → RAM ring (64) → **flash queue** (LittleFS on the `spiffs` partition, ~780 events with Minimal SPIFFS) every loop pass, online or offline. Survives power cuts. Uploaded oldest-first when online (4 per pass).
- Events: history snapshot (every 10 min; offline unchanged ones skipped but ≥ 1/hour; plus every tank level change and every motor state change), motor log (each run), alert raised, alert resolved.
- Times: events from a boot that later gets NTP time get the exact time. If the hub restarted before ever getting the time, the event uses last known time + uptime and is uploaded with `timeApprox: true`.
- Queue full → oldest not-yet-uploaded events dropped. No flash partition → RAM only (old behaviour).
- Small risk: a power cut between a successful upload and saving the "uploaded" mark can upload one event twice.

## 8. Timing

Status heartbeat 5 s (app marks offline after 45 s) · commands every 3 s · config every 30 s · history every 10 min (also offline) · token refresh 55 min · reconnect after 30 s of failed writes · CT RMS every 0.5 s · scan 30 s · pair 5 tries × 1.5 s · watchdog 30 s.

## 9. Wi-Fi setup

Hotspot `AquaDrops-xxxx`, password `Aquadrops@123`. Wi-Fi connect timeout 30 s. BOOT held 10 s = forget Wi-Fi. Portal closes after 5 min idle if Wi-Fi is saved.

## 10. Serial commands (115200)

STATUS, HELP, SCAN, PAIR, UNPAIR, MOTOR ON/OFF, MODE AUTO/MANUAL, CLEAR, COOLDOWN, PHASES, AMPS, CAL, LEVEL, UG ON/OFF, BUTTON, OTA, PUSH, REG, CODE, AUTH, RESTART, SIM LEVEL / INLET / AMPS / UG.

## 11. Not yet verified on hardware

Everything above is compiled only (hub 2.3.0 for ESP32 min_spiffs, node 1.0.0 for NodeMCU). Not yet tested on real hardware: flash event queue + power-cut recovery, LoRa link hub ⇄ node, pairing, relay, CTs, UG floats, motor button, inlet rule, battery deep sleep, OTA + rollback.
