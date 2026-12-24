/*
 * ╔═══════════════════════════════════════════════════════════════╗
 * ║   Aqua Drops — Hub Firmware (version: FW_VERSION in hub_config.h) ║
 * ║   ESP32 + Wi-Fi + Firebase REST + LoRa tank node + CT motor   ║
 * ╚═══════════════════════════════════════════════════════════════╝
 *
 * Board     : ESP32 Dev Module (Arduino-ESP32 core 3.x; 2.x should also work)
 * Libraries : ArduinoJson 7.x (or 6.x)  ·  LoRa by Sandeep Mistry
 * Serial    : 115200 baud, "Both NL & CR". Type HELP.
 *
 * Tabs (all in this one folder, open hub_firmware.ino in Arduino IDE):
 *   hub_config.h     pins, limits, timing          ← edit here
 *   lora_protocol.h  hub ⇄ node packet layout
 *   hub_types.h      shared structs
 *   control.ino      motor state machine, auto mode, protection, alerts, buzzer/LED
 *   ct_sensor.ino    true-RMS current on 1 or 3 CTs
 *   lora_link.ino    node packets, scan, pairing
 *   cloud.ino        Firebase sign-in, status, config, commands, event upload
 *   wifi_setup.ino   hotspot + captive setup page, BOOT reset, claim code
 *   serial_cmds.ino  bench-test commands
 *   secrets.h        FB_API_KEY + FB_HUB_PASS (git-ignored; copy secrets.example.h)
 *
 * Two tasks:
 *   control task (priority 2) — sensors, LoRa, relay, protection, auto mode.
 *                               Never touches the network → keeps working offline.
 *   Arduino loop (priority 1) — Wi-Fi, Firebase, Serial. May block on HTTP.
 *   Shared data (gs, gcfg, event ring) is guarded by the g_mx mutex.
 */

#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <time.h>
#include <WebServer.h>
#include <DNSServer.h>
#include <Preferences.h>
#include <SPI.h>
#include <LoRa.h>
#include <esp_task_wdt.h>
#include <esp_mac.h>           // esp_read_mac: device ID from the chip (eFuse)

#include "secrets.h"         // FB_API_KEY, FB_HUB_PASS
#include "hub_config.h"
#include "hub_types.h"
#include "lora_protocol.h"

// ═══════════════════════════════════════════════════════════════════
//  GLOBALS
// ═══════════════════════════════════════════════════════════════════
HubState          gs;
HubConfig         gcfg;
SemaphoreHandle_t g_mx;
#define LOCK()   xSemaphoreTake(g_mx, portMAX_DELAY)
#define UNLOCK() xSemaphoreGive(g_mx)

HubEvent   g_ev[EVENT_RING];
int        g_evHead = 0, g_evCount = 0;     // oldest at g_evHead
Discovered g_disc[MAX_DISCOVERED];
int        g_discN = 0;

String   g_token;
String   g_deviceMac;            // "AA:BB:CC:DD:EE:FF" = device ID
String   g_deviceMacEncoded;     // "AA%3ABB%3A..." for REST URLs
uint32_t g_hubId = 0;            // low 4 bytes of MAC, used in LoRa packets
String   g_claimCode;
String   g_wifiSsid, g_wifiPass;
bool     g_registered = false;
volatile LedMode g_ledMode = LED_OFF;
volatile bool    g_portalActive = false;
volatile bool    g_restartRequested = false;
volatile uint32_t g_ctlBeat = 0;        // control task heartbeat (OTA self-test)
TaskHandle_t     g_controlTask = nullptr;

// ═══════════════════════════════════════════════════════════════════
//  SETUP
// ═══════════════════════════════════════════════════════════════════
void setup() {
  // 1) Relay OFF before anything else.
  pinMode(RELAY_PIN, OUTPUT);
  digitalWrite(RELAY_PIN, RELAY_ACTIVE_HIGH ? LOW : HIGH);

  Serial.begin(115200);
  delay(200);
  Serial.println(F("\n╔═══════════════════════════════════╗"));
  Serial.println(F("║   Aqua Drops Hub  v" FW_VERSION "          ║"));
  Serial.println(F("╚═══════════════════════════════════╝"));

  pinMode(RESET_BTN_PIN, INPUT_PULLUP);
  ugBegin();
  buttonBegin();
  if (BUZZER_PIN >= 0)     { pinMode(BUZZER_PIN, OUTPUT);     digitalWrite(BUZZER_PIN, LOW); }
  if (STATUS_LED_PIN >= 0) { pinMode(STATUS_LED_PIN, OUTPUT); digitalWrite(STATUS_LED_PIN, LOW); }
  if (LORA_LED_PIN >= 0)   { pinMode(LORA_LED_PIN, OUTPUT);   digitalWrite(LORA_LED_PIN, LOW); }

  g_mx = xSemaphoreCreateMutex();

  // 2) Last known settings from flash → auto mode works with no internet.
  loadConfigNvs();
  loadLocalNvs();               // CT calibration, paired node, active alerts
  otaBootCheck();               // fresh image on trial? rolled back? last OTA result
  evqBegin();                   // offline event queue in flash (survives power cuts)
  gs.autoMode   = strcmp(gcfg.operatingMode, "manual") != 0;
  controlBoot();                // saved fault → stay in fault; else 3 min power-on wait

  // 3) Identity: MAC = device ID; device code printed on every boot.
  // Read from the chip (eFuse), not WiFi.macAddress(): on Arduino core 3.x that
  // returns 00:00:00:00:00:00 until the Wi-Fi driver has fully started, which
  // registered every hub as devices/00:00:00:00:00:00 (fixed in 2.5.2).
  // Same value WiFi.macAddress() gives once Wi-Fi runs.
  WiFi.mode(WIFI_STA);
  uint8_t mac[6] = {0};
  esp_read_mac(mac, ESP_MAC_WIFI_STA);
  char macStr[18];
  snprintf(macStr, sizeof(macStr), "%02X:%02X:%02X:%02X:%02X:%02X",
           mac[0], mac[1], mac[2], mac[3], mac[4], mac[5]);
  g_deviceMac        = macStr;
  g_deviceMacEncoded = g_deviceMac; g_deviceMacEncoded.replace(":", "%3A");
  g_hubId = pktGet32(mac + 2);
  ensureClaimCode();
  Serial.printf("[Hub ] Device ID  : %s\n", g_deviceMac.c_str());
  Serial.printf("[Hub ] Device code: %s   (type this in the app → Add Hub)\n", g_claimCode.c_str());

  // 4) Watchdog + control task (motor safety runs from here on, online or not).
  wdtInit();
  xTaskCreatePinnedToCore(controlTask, "control", 8192, nullptr, 2, &g_controlTask, 1);

  // 5) Wi-Fi: none saved → setup hotspot (never returns; restarts after Save).
  //    Saved but cannot join → hotspot with the error; after 5 idle minutes the
  //    hub leaves the hotspot and keeps running offline, retrying Wi-Fi.
  if (!loadWifiCreds()) {
    Serial.println(F("[WiFi] No saved Wi-Fi → setup hotspot"));
    runSetupPortal(takeLastError(), false);
  }
  g_ledMode = LED_CONNECTING;
  if (!connectSavedWifi()) {
    setLastError("Could not connect to \"" + g_wifiSsid + "\". Check the password and try again.");
    runSetupPortal(takeLastError(), true);   // returns after 5 idle minutes
    WiFi.mode(WIFI_STA);
    WiFi.setAutoReconnect(true);
    WiFi.begin(g_wifiSsid.c_str(), g_wifiPass.c_str());
  } else {
    takeLastError();
    Serial.printf("[WiFi] ✓ IP %s\n", WiFi.localIP().toString().c_str());
  }

  // 6) UTC time (Firestore timestamps). Waits max 5 s; keeps syncing later.
  configTime(0, 0, "pool.ntp.org", "time.google.com");
  for (int i = 0; i < 10 && !timeSynced(); i++) delay(500);
  Serial.printf("[NTP ] %s\n", timeSynced() ? nowISO().c_str() : "not synced yet");

  cloudBegin();                 // sign in + register (retried from loop if it fails)
  printHelp();

  esp_task_wdt_add(NULL);       // watch the Arduino loop too
  Serial.println(F("[Hub ] Ready\n"));
}

// ═══════════════════════════════════════════════════════════════════
//  LOOP = network side (Wi-Fi, Firebase, Serial). Motor control is in controlTask.
// ═══════════════════════════════════════════════════════════════════
void loop() {
  esp_task_wdt_reset();
  if (Serial.available()) handleSerial();
  evqPersist();                 // new events RAM → flash, online or not
  evqTimeTick();                // remember this boot's real time for offline events
  cloudTick();
  otaVerifyTick();              // new firmware on trial: mark valid or roll back
  if (g_restartRequested) restartHub("factory reset");
  delay(10);
}

// ── Watchdog: one timeout for both tasks (HTTP calls are ≤ 10 s each) ──
void wdtInit() {
#if defined(ESP_ARDUINO_VERSION_MAJOR) && ESP_ARDUINO_VERSION_MAJOR >= 3
  esp_task_wdt_config_t c = {};
  c.timeout_ms     = WDT_TIMEOUT_S * 1000;
  c.idle_core_mask = 0;
  c.trigger_panic  = true;
  if (esp_task_wdt_reconfigure(&c) != ESP_OK) esp_task_wdt_init(&c);
#else
  esp_task_wdt_init(WDT_TIMEOUT_S, true);
#endif
}

// Deliberate restart: relay off, best-effort hubOnline=false, then reboot.
void restartHub(const char* why) {
  Serial.printf("[Hub ] Restart: %s\n", why);
  digitalWrite(RELAY_PIN, RELAY_ACTIVE_HIGH ? LOW : HIGH);
  if (WiFi.status() == WL_CONNECTED && !g_token.isEmpty()) cloudMarkOffline();
  delay(300);
  ESP.restart();
}
