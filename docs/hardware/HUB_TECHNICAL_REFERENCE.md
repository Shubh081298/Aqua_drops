# Aqua Drops — Hub Technical Reference

Living document: updated every time the hub (or node) changes.
Source of truth for values is `firmware/hub/hub_firmware/hub_config.h`.

| | |
|---|---|
| Firmware version | **2.2.0** |
| Branch | `feature/hub-wifi-provisioning` (merged into `ui/owner-approval-ui`) |
| Last commit | `c058bf6` (OTA), rules `0d95d06` |
| Board | ESP32 DevKit / ESP32-WROOM-32 (not WROVER: GPIO16 used) |
| Arduino core | esp32 3.3.8 |
| Partition scheme | **Minimal SPIFFS (1.9MB APP with OTA)**, required for OTA |
| Firmware size | 1,211,155 B = 61 % of the 1,966,080 B app slot |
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

Diagrams: `docs/hardware/hub_pinout.png`, `docs/hardware/hub_wiring.png`.

## 2. Tank node (planned, firmware not written yet)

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
| PCF8574 P4 | Inlet probe |
| PCF8574 P5–P7 | spare |
| RFM95W SCK / MISO / MOSI / NSS / RST | GPIO 14 / 12 / 13 / 15 / 16 |
| RFM95W DIO0 | not connected (radio polled) |
| Reset button | GPIO 0 (hold 10–15 s = wipe pairing, back to new-node mode) |
| Status LED | GPIO 2 |

Node behaviour:
- Unpaired: sends DISCOVERY with its ID every ~3 s.
- Owner taps "Node search" in the app → hub scans 30 s → owner adds the node → hub sends PAIR_CMD → node stores hub ID, replies PAIR_ACK, stops discovery.
- Paired node accepts only its own hub; another hub cannot take it until it is reset.
- Sends DATA every ~10 s and immediately on any change.
- Inlet probe check: tap water may be too weak for the PCF8574's internal pull-up; test, add a transistor stage if needed.

## 3. LoRa link

866 MHz, SF7, BW 125 kHz, CR 4/5, sync word 0xA5, CRC on, TX 17 dBm. Little-endian, last byte = XOR of all previous bytes. `nodeId` = low 4 bytes of node MAC, `hubId` = low 4 bytes of hub MAC.

| Packet | Dir | Layout | Len |
|---|---|---|---|
| DISCOVERY 0x01 | node → hub | type, nodeId[4], fwVersion, xor | 7 |
| PAIR_CMD 0x02 | hub → node | type, nodeId[4], hubId[4], nodeAddr, xor | 11 |
| PAIR_ACK 0x03 | node → hub | type, nodeId[4], hubId[4], xor | 10 |
| DATA 0x04 | node → hub | type, nodeId[4], hubId[4], seq, level 0–4, flags, xor | 13 |

DATA flags: bit0 = inlet wet, bit1 = inlet 2 (unused, always 0), bit2 = float fault.
Defined in `firmware/hub/hub_firmware/lora_protocol.h`; the node must copy this file.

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
| **Inlet no-water rule** | **planned:** motor ON and inlet dry for N s (default 2 min, set in app) → stop + alert |

**UG tank (hub floats):** debounce 3 s. Bottom dry → start refused / running motor stopped (`ug_empty`), alert `ug_tank_empty`. Auto restarts only once the middle float is wet again. Impossible pattern → validity "fault".

**Motor push button (GPIO 16):** hold 3 s. Motor on → stop (any mode), switch to manual, 1 beep. Motor off + manual → start, 1 beep. Auto / status-only → refused, 3 beeps.

**Level stages (app):** no float wet = Empty (red), bottom only = Low, middle = Half, next = High, top = Full.

## 5. Firestore

`devices/{MAC}` (device ID = hub MAC "AA:BB:…").

**status/current (hub writes):** waterLevelPercent, levelValidity, motorState, motorStateSince, motorMode, motorRunningSince, motorConfirmedRunning, motorCurrentAmps, ctAmps, motorPhases, cooldownSeconds, faultReason, inletFlowDetected, hubOnline, lastSeenAt, nodeRssi, wifiRssi, nodePaired, scanActive, activeAlertCount, ugTankLevelPercent, ugTankLevelValidity, firmwareVersion, otaState, otaProgress, otaTargetVersion, otaMessage.

**config/settings (app writes, hub polls every 30 s):** operatingMode, motorEnabled, motorPhases, levelPercentages, minLevelPercent, maxLevelPercent, cooldownMinutes, alertLowLevelPct, alertMotorOverloadAmps, alertOfflineMinutes, ugTankEnabled, ugLevelPercentages [3 ascending, ≤100], configVersion.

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

## 7. Timing

Status heartbeat 5 s (app marks offline after 45 s) · commands every 3 s · config every 30 s · history every 10 min · token refresh 55 min · reconnect after 30 s of failed writes · CT RMS every 0.5 s · scan 30 s · pair 5 tries × 1.5 s · watchdog 30 s.

## 8. Wi-Fi setup

Hotspot `AquaDrops-xxxx`, password `Aquadrops@123`. Wi-Fi connect timeout 30 s. BOOT held 10 s = forget Wi-Fi. Portal closes after 5 min idle if Wi-Fi is saved.

## 9. Serial commands (115200)

STATUS, HELP, SCAN, PAIR, UNPAIR, MOTOR ON/OFF, MODE AUTO/MANUAL, CLEAR, COOLDOWN, PHASES, AMPS, CAL, LEVEL, UG ON/OFF, BUTTON, OTA, PUSH, REG, CODE, AUTH, RESTART, SIM LEVEL / INLET / AMPS / UG.

## 10. Not yet verified on hardware

Everything above is compiled only. Not yet tested on a real hub: LoRa, relay, CTs, UG floats, motor button, OTA + rollback.
