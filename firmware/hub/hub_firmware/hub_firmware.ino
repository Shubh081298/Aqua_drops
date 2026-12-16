/*
 * ╔═══════════════════════════════════════════════════╗
 * ║   Aqua Drops — Hub Firmware (Test Mode)           ║
 * ║   ESP32 + WiFi + Firebase REST                    ║
 * ║   No LoRa, No Sensors — Serial simulation only    ║
 * ╚═══════════════════════════════════════════════════╝
 *
 * Board   : ESP32 Dev Module (Arduino-ESP32 core 2.x or 3.x)
 * Libraries needed (install via Library Manager):
 *   - ArduinoJson  v6.x  (Benoit Blanchon)
 * Built into the ESP32 core (nothing to install):
 *   WiFi, WebServer, DNSServer, Preferences, HTTPClient, WiFiClientSecure
 *
 * Serial Monitor: 115200 baud, "Both NL & CR" line ending
 *
 * What this does:
 *   0. No saved Wi-Fi → opens hotspot "AquaDrops-XXXX" with a setup page
 *      at http://192.168.4.1 (captive portal). Owner picks the home Wi-Fi,
 *      hub saves it to flash (NVS) and restarts.
 *      Hold BOOT (GPIO0) 10 s at any time → forget Wi-Fi → hotspot again.
 *   1. Connects to the saved WiFi (30 s timeout → back to hotspot + error)
 *   2. Authenticates with Firebase (email/password → ID token)
 *   3. Registers device in Firestore with ownerId:"" (unclaimed)
 *   4. Every 5s  → PATCHes devices/{mac}/status/current in Firestore
 *   5. Every 3s  → polls devices/{mac}/commands for pending commands
 *   6. Serial input → simulate water level, motor, floats, etc.
 *
 * FIELD NAMES match Flutter DeviceStatusModel exactly.
 * STATUS path: devices/{mac}/status/current
 */

#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <time.h>
#include <WebServer.h>
#include <DNSServer.h>
#include <Preferences.h>

// ═══════════════════════════════════════════════════════════
//  ★  CONFIGURATION — fill these in before flashing  ★
//  Do NOT commit real values. Customer Wi-Fi is NOT set here:
//  it is entered on the hotspot setup page and saved in NVS.
// ═══════════════════════════════════════════════════════════

// Secrets: copy secrets.example.h → secrets.h (git-ignored) and fill it in.
#include "secrets.h"

// Firebase → Project settings → General → Web API key
// FB_API_KEY is in secrets.h (git-ignored)
#define FB_PROJECT_ID   "water-level-moinitoring"   // note: typo is in the actual project name

// A Firebase Auth user for the hub device.
// Firebase Console → Authentication → Users → Add user
// Email must match isHub() in firestore.rules.
#define FB_HUB_EMAIL    "hub@aquadrops.com"
// FB_HUB_PASS is in secrets.h (git-ignored)

// ── Wi-Fi setup (hotspot provisioning) ──────────────────────
#define AP_SSID_PREFIX     "AquaDrops-"     // + last 4 hex of MAC
#define AP_PASSWORD        "Aquadrops@123"  // same for all hubs; "" = open, else 8+ chars
#define WIFI_CONNECT_MS    30000UL          // give up joining after 30 s
#define RESET_BTN_PIN      0                // BOOT button (active LOW)
#define RESET_HOLD_MS      10000UL          // hold 10 s → forget Wi-Fi
#define LED_PIN            2                // onboard LED; -1 if none
#define BUZZER_PIN         -1               // set to your buzzer GPIO; -1 if none
#define NVS_NAMESPACE      "aquadrops"

// ── Safety limits (must match app AppConstants) ─────────────
#define CMD_EXPIRY_SEC         120UL         // 2 minutes
#define MOTOR_MAX_RUNTIME_MS   (2UL * 60UL * 60UL * 1000UL)  // 2 hours
#define CT_RUNNING_THRESHOLD   0.5f          // amps — confirms motor is drawing current

// ── Motor sequence (M1) ─────────────────────────────────────
#define RELAY_PIN              -1            // motor relay GPIO; -1 = simulated (no relay yet)
#define RELAY_ACTIVE_HIGH      true          // false if your relay module is active-LOW
#define MOTOR_CONFIRM_MS       10000UL       // relay on → must see current within 10 s
#define MOTOR_STOP_MS          5000UL        // relay off → current must drop within 5 s
#define DEFAULT_COOLDOWN_MS    (10UL * 60UL * 1000UL)  // 10 min (app default; M3 reads config)
#define SIM_AMPS_RUNNING       2.4f          // simulated current when relay is on
#define SIM_AMPS_DELAY_MS      2000UL        // simulated current appears 2 s after relay on

// ═══════════════════════════════════════════════════════════
//  TIMING
// ═══════════════════════════════════════════════════════════
#define STATUS_INTERVAL_MS    5000UL
#define COMMAND_POLL_MS       3000UL
#define TOKEN_REFRESH_MS      (55UL * 60UL * 1000UL)   // 55 min (token expires at 60)

// ═══════════════════════════════════════════════════════════
//  DEVICE STATE
// ═══════════════════════════════════════════════════════════
struct HubState {
  bool   f[4]    = {};           // float switches 0-3 (index 0 = Float 1)
  int    level   = 0;            // 0-4 — computed from floats
  // motorState: "idle" | "requested" | "running" | "stopping" | "cooldown" | "fault"
  String motorState  = "idle";
  String motorMode   = "manual"; // "manual" | "auto"
  float  amps        = 0.0f;     // CT sensor reading
  bool   inlet1      = false;
  bool   inlet2      = false;
  unsigned long motorStartedAt = 0;  // millis() when motor started, 0 if not running
  int    activeAlertCount = 0;
  // ── M1 motor sequence ──
  bool   relayOn          = false;
  unsigned long stateSince = 0;      // millis() when motorState last changed
  unsigned long cooldownMs = DEFAULT_COOLDOWN_MS;
  String faultReason      = "";
  bool   simAutoAmps      = true;    // SIM: current follows relay (SIM AMPS AUTO/MANUAL)
};

HubState     gs;

// ── Motor sequence (M1) prototypes ──────────────────────────
void   setRelay(bool on);
void   setMotorState(const String& st);
String startMotor(const char* source);   // "" = accepted, else reason refused
String stopMotor(const char* source);
void   motorFault(const String& reason);
void   motorTick();
String       g_token;
String       g_deviceMac;        // e.g. "00:24:F4:47:20:07"
String       g_deviceMacEncoded; // "00%3A24%3AF4%3A47%3A20%3A07" — URL-safe
bool         g_registered = false;
unsigned long t_status = 0, t_cmd = 0, t_token = 0;

// ═══════════════════════════════════════════════════════════
//  PROTOTYPES
// ═══════════════════════════════════════════════════════════
bool   fbAuth();
bool   registerDevice();
bool   pushStatus();
void   pollCommands();
bool   firestorePatch(const String& docPath, const String& body,
                      const String& fieldMask = "");
void   markCommandDone(const String& docName, const String& status, const String& msg = "");
void   handleSerial();
void   calcLevel();
void   printStatus();
void   printHelp();
String nowISO();
String millisToISO(unsigned long startedAtMs);
String jsonEscape(const String& in);
String urlEncodeMac(const String& mac);

// ── Wi-Fi provisioning ───────────────────────────────────────
Preferences  prefs;
WebServer    setupServer(80);
DNSServer    dnsServer;
String       g_wifiSsid, g_wifiPass;
String       g_scanOptions;          // cached <option> list for the setup page
unsigned long g_btnDownAt = 0;

bool   loadWifiCreds();
void   saveWifiCreds(const String& ssid, const String& pass);
void   clearWifiCreds();
void   setLastError(const String& msg);
String takeLastError();
bool   connectSavedWifi();
void   runSetupPortal(const String& errorMsg);   // never returns
void   checkFactoryReset();
void   indicateSetupMode();
String htmlEscape(const String& s);
void   scanNetworks();

// ── Claim code ───────────────────────────────────────────────
// 6 characters, generated once and kept in NVS forever (survives the
// BOOT factory reset, so a sticker on the box stays valid). The owner types
// it in the app; Firestore rules only allow a claim with the right code.
// Published as claims/{code} → { deviceId }, never on the device doc.
String g_claimCode;
void   ensureClaimCode();
bool   publishClaimCode();

// ═══════════════════════════════════════════════════════════
//  SETUP
// ═══════════════════════════════════════════════════════════
void setup() {
  Serial.begin(115200);
  delay(300);

  Serial.println(F("\n╔═══════════════════════════════════╗"));
  Serial.println(F("║  Aqua Drops Hub — Test Mode v1.1  ║"));
  Serial.println(F("╚═══════════════════════════════════╝"));

  pinMode(RESET_BTN_PIN, INPUT_PULLUP);
  if (LED_PIN >= 0)    { pinMode(LED_PIN, OUTPUT);    digitalWrite(LED_PIN, LOW); }
  if (BUZZER_PIN >= 0) { pinMode(BUZZER_PIN, OUTPUT); digitalWrite(BUZZER_PIN, LOW); }

  // ── WiFi: saved creds → join; none / failure → setup hotspot ──
  if (!loadWifiCreds()) {
    Serial.println(F("[WiFi] No saved Wi-Fi → setup hotspot"));
    runSetupPortal(takeLastError());          // never returns
  }
  if (!connectSavedWifi()) {
    // Keep the creds (owner may just need to fix the router); show the
    // error on the setup page. Saving new creds there overwrites them.
    setLastError("Could not connect to \"" + g_wifiSsid +
                 "\". Check the password and try again.");
    runSetupPortal(takeLastError());          // never returns
  }
  takeLastError();                            // joined OK → clear old error
  Serial.printf("[WiFi] ✓  IP: %s\n", WiFi.localIP().toString().c_str());
  int tries = 0;

  // ── Capture MAC (use as device ID) ──────────────────────
  g_deviceMac        = WiFi.macAddress();  // "AA:BB:CC:DD:EE:FF"
  g_deviceMacEncoded = urlEncodeMac(g_deviceMac);
  Serial.printf("[Hub ] MAC / Device ID: %s\n", g_deviceMac.c_str());
  ensureClaimCode();
  Serial.printf("[Hub ] Device code (for Add Hub): %s\n", g_claimCode.c_str());

  // ── NTP (UTC — Firestore timestamps must be UTC) ────────
  configTime(0, 0, "pool.ntp.org", "time.google.com");
  Serial.print(F("[NTP ] Syncing UTC time"));
  time_t now = 0; tries = 0;
  while (now < 1000000000UL && tries < 20) { time(&now); delay(500); Serial.print('.'); tries++; }
  Serial.println(F(" ✓"));

  // ── Firebase Auth ───────────────────────────────────────
  Serial.print(F("[Auth] Authenticating with Firebase"));
  fbAuth() ? Serial.println(F(" ✓")) : Serial.println(F(" ✗"));

  // ── Register device in Firestore ────────────────────────
  if (!g_token.isEmpty()) {
    Serial.print(F("[Reg ] Registering device"));
    registerDevice() ? Serial.println(F(" ✓")) : Serial.println(F(" ✗"));
  }

  printHelp();
  Serial.println(F("[Hub ] Ready — pushing status every 5s, polling commands every 3s\n"));
}

// ═══════════════════════════════════════════════════════════
//  LOOP
// ═══════════════════════════════════════════════════════════
void loop() {
  unsigned long now = millis();

  checkFactoryReset();

  // Registration failed at boot (Wi-Fi/Firebase hiccup) → retry every 30 s,
  // otherwise the owner would never see this hub in Add Hub.
  static unsigned long t_reg = 0;
  if (!g_registered && WiFi.status() == WL_CONNECTED && now - t_reg >= 30000UL) {
    t_reg = now;
    if (g_token.isEmpty()) fbAuth();
    if (!g_token.isEmpty()) {
      Serial.print(F("[Reg ] Retrying registration"));
      registerDevice() ? Serial.println(F(" ✓")) : Serial.println(F(" ✗"));
    }
  }

  if (Serial.available())                           handleSerial();
  if (now - t_status >= STATUS_INTERVAL_MS)         { pushStatus();    t_status = now; }
  if (now - t_cmd    >= COMMAND_POLL_MS)             { pollCommands();  t_cmd    = now; }
  if (now - t_token  >= TOKEN_REFRESH_MS)            { Serial.print(F("[Auth] Token refresh")); fbAuth(); t_token = now; }

  // ── Motor sequence + max-runtime safety (see motorTick) ──
  motorTick();
}

// ═══════════════════════════════════════════════════════════
//  FIREBASE AUTH
// ═══════════════════════════════════════════════════════════
bool fbAuth() {
  WiFiClientSecure c; c.setInsecure();
  HTTPClient h;
  h.begin(c, F("https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=" FB_API_KEY));
  h.addHeader(F("Content-Type"), F("application/json"));

  StaticJsonDocument<256> req;
  req[F("email")]             = FB_HUB_EMAIL;
  req[F("password")]          = FB_HUB_PASS;
  req[F("returnSecureToken")] = true;
  String body; serializeJson(req, body);

  int code = h.POST(body);
  if (code == 200) {
    StaticJsonDocument<2048> resp;
    deserializeJson(resp, h.getString());
    g_token  = resp[F("idToken")].as<String>();
    t_token  = millis();
    h.end();
    return true;
  }
  Serial.printf(" ✗  HTTP %d\n", code);
  h.end();
  return false;
}

// ═══════════════════════════════════════════════════════════
//  FIRESTORE PATCH HELPER
//  docPath  : relative path, e.g. "devices/00%3A.../status/current"
//  body     : complete Firestore {"fields":{...}} JSON
//  fieldMask: comma-separated field names for updateMask (empty = replace all)
// ═══════════════════════════════════════════════════════════
bool firestorePatch(const String& docPath, const String& body,
                    const String& fieldMask) {
  String url = "https://firestore.googleapis.com/v1/projects/"
               FB_PROJECT_ID "/databases/(default)/documents/" + docPath;

  if (!fieldMask.isEmpty()) {
    // Build ?updateMask.fieldPaths=a&updateMask.fieldPaths=b&...
    String mask = (docPath.indexOf('?') >= 0) ? "&" : "?";
    int start = 0, end;
    while ((end = fieldMask.indexOf(',', start)) != -1) {
      mask += "updateMask.fieldPaths=" + fieldMask.substring(start, end) + "&";
      start = end + 1;
    }
    mask += "updateMask.fieldPaths=" + fieldMask.substring(start);
    url += mask;
  }

  WiFiClientSecure c; c.setInsecure();
  HTTPClient h;
  h.begin(c, url);
  h.addHeader(F("Content-Type"), F("application/json"));
  h.addHeader(F("Authorization"), "Bearer " + g_token);
  h.setTimeout(8000);

  int code = h.PATCH(body);
  h.end();
  return (code == 200);
}

// ═══════════════════════════════════════════════════════════
//  REGISTER DEVICE → devices/{mac}
//  Writes: hardwareId, ownerId:"" (unclaimed), status, firmwareVersion
//  ownerId:"" is CRITICAL — the Flutter Search Hub query needs it
// ═══════════════════════════════════════════════════════════
bool registerDevice() {
  String docPath = "devices/" + g_deviceMacEncoded;
  String ts = nowISO();

  // 1) First boot: create the doc ONLY if it does not exist yet
  //    (currentDocument.exists=false), so ownerId:"" never overwrites a claim.
  String createBody =
    "{\"fields\":{"
      "\"hardwareId\":{\"stringValue\":\"" + g_deviceMac + "\"},"
      "\"ownerId\":{\"stringValue\":\"\"},"          // ← empty = unclaimed, findable by Search Hub
      "\"status\":{\"stringValue\":\"active\"},"
      "\"hubOnline\":{\"booleanValue\":true},"
      "\"firmwareVersion\":{\"stringValue\":\"1.0.1\"},"
      "\"registeredAt\":{\"timestampValue\":\"" + ts + "\"},"
      "\"createdAt\":{\"timestampValue\":\"" + ts + "\"}"
    "}}";
  bool ok = firestorePatch(docPath + "?currentDocument.exists=false", createBody);

  // 2) Doc already exists (reboot): only refresh heartbeat fields,
  //    leaving ownerId, deviceName, status etc. untouched.
  if (!ok) {
    String updBody =
      "{\"fields\":{"
        "\"hardwareId\":{\"stringValue\":\"" + g_deviceMac + "\"},"
        "\"hubOnline\":{\"booleanValue\":true},"
        "\"firmwareVersion\":{\"stringValue\":\"1.0.1\"}"
      "}}";
    ok = firestorePatch(docPath, updBody, "hardwareId,hubOnline,firmwareVersion");
  }
  if (ok) ok = publishClaimCode();   // owner needs claims/{code} to find this hub
  if (ok) {
    g_registered = true;
    Serial.printf("[Reg ] Device doc written at devices/%s\n", g_deviceMac.c_str());
  }
  return ok;
}

// ═══════════════════════════════════════════════════════════
//  PUSH STATUS → devices/{mac}/status/current
//
//  Field names MUST match Flutter DeviceStatusModel:
//    waterLevelPercent, levelValidity, motorState, motorMode,
//    hubStatus, inletFlowDetected, motorCurrentAmps,
//    motorConfirmedRunning, rssi, activeAlertCount, lastSeenAt
// ═══════════════════════════════════════════════════════════
bool pushStatus() {
  if (g_token.isEmpty()) {
    Serial.println(F("[Push] No token — skipping"));
    return false;
  }

  // Convert integer level (0-4) to percentage (0-100)
  float levelPercent = (gs.level / 4.0f) * 100.0f;

  // Confirm motor is actually running via CT current reading
  bool motorConfirmedRunning = (gs.amps > CT_RUNNING_THRESHOLD);

  // Inlet flow: either inlet sensor active
  bool inletFlow = gs.inlet1 || gs.inlet2;

  // hubStatus string — Flutter DeviceStatusModel.isOnline checks this
  const char* hubStatus = "online";

  String now = nowISO();

  // Build Firestore fields — names match DeviceStatusModel exactly
  String body = "{\"fields\":{"
    "\"waterLevelPercent\":{\"doubleValue\":"   + String(levelPercent, 2)                             + "},"
    "\"levelValidity\":{\"stringValue\":\"valid\"},"
    "\"motorState\":{\"stringValue\":\""         + gs.motorState                                       + "\"},"
    "\"motorMode\":{\"stringValue\":\""          + gs.motorMode                                        + "\"},"
    "\"hubStatus\":{\"stringValue\":\""          + String(hubStatus)                                   + "\"},"
    "\"inletFlowDetected\":{\"booleanValue\":"   + (inletFlow ? "true" : "false")                      + "},"
    "\"motorCurrentAmps\":{\"doubleValue\":"     + String(gs.amps, 3)                                  + "},"
    "\"motorConfirmedRunning\":{\"booleanValue\":" + (motorConfirmedRunning ? "true" : "false")        + "},"
    "\"rssi\":{\"integerValue\":\""              + String(WiFi.RSSI())                                 + "\"},"
    "\"activeAlertCount\":{\"integerValue\":\""  + String(gs.activeAlertCount)                         + "\"},"
    "\"lastSeenAt\":{\"timestampValue\":\""      + now                                                  + "\"},"
    "\"motorStateSince\":{\"timestampValue\":\"" + millisToISO(gs.stateSince)                         + "\"},"
    "\"cooldownSeconds\":{\"integerValue\":\""   + String(gs.cooldownMs / 1000UL)                     + "\"},"
    "\"faultReason\":{\"stringValue\":\""       + jsonEscape(gs.faultReason)                          + "\"}";

  // motorRunningSince — only when motor is running
  if (gs.motorStartedAt > 0 &&
      (gs.motorState == "running" || gs.motorState == "stopping")) {
    body += ",\"motorRunningSince\":{\"timestampValue\":\"" + millisToISO(gs.motorStartedAt) + "\"}";
  }

  body += "}}";

  String docPath = "devices/" + g_deviceMacEncoded + "/status/current";
  bool ok = firestorePatch(docPath, body);

  if (ok) {
    Serial.printf("[Push] ✓  level=%.0f%%  motor=%s  amps=%.1fA  rssi=%d\n",
                  levelPercent, gs.motorState.c_str(), gs.amps, WiFi.RSSI());
  } else {
    Serial.println(F("[Push] ✗  Firestore write failed"));
  }
  return ok;
}

// ═══════════════════════════════════════════════════════════
//  POLL COMMANDS → devices/{mac}/commands (status == "pending")
//
//  SAFETY:
//  1. Check createdAt timestamp — reject commands older than CMD_EXPIRY_SEC
//  2. Never execute a command without checking its age
// ═══════════════════════════════════════════════════════════
void pollCommands() {
  if (g_token.isEmpty()) return;

  String url =
    "https://firestore.googleapis.com/v1/projects/"
    FB_PROJECT_ID "/databases/(default)/documents/devices/"
    + g_deviceMacEncoded + ":runQuery";

  const char* qBody = R"({
    "structuredQuery": {
      "from": [{"collectionId": "commands"}],
      "where": {
        "fieldFilter": {
          "field": {"fieldPath": "status"},
          "op": "EQUAL",
          "value": {"stringValue": "pending"}
        }
      },
      "orderBy": [{"field": {"fieldPath": "createdAt"}, "direction": "ASCENDING"}],
      "limit": 1
    }
  })";

  WiFiClientSecure c; c.setInsecure();
  HTTPClient h;
  h.begin(c, url);
  h.addHeader(F("Content-Type"), F("application/json"));
  h.addHeader(F("Authorization"), "Bearer " + g_token);
  h.setTimeout(8000);

  int code = h.POST(qBody);
  if (code != 200) { h.end(); return; }

  DynamicJsonDocument resp(4096);
  DeserializationError err = deserializeJson(resp, h.getString());
  h.end();
  if (err || !resp[0].containsKey("document")) return;

  JsonObject doc      = resp[0]["document"];
  JsonObject fields   = doc["fields"].as<JsonObject>();
  String     docName  = doc["name"].as<String>();

  // ── Command type (Flutter writes field "commandType") ───
  String cmdType = fields["commandType"]["stringValue"] | "";
  if (cmdType.isEmpty()) cmdType = fields["type"]["stringValue"] | "";  // legacy
  if (cmdType.isEmpty()) {
    Serial.println(F("[CMD] ⚠ Command missing 'type' field — ignoring"));
    return;
  }

  // ── EXPIRY CHECK (SAFETY CRITICAL) ──────────────────────
  // createdAt is a Firestore timestampValue "2024-01-01T12:00:00Z"
  String createdAtStr = fields["createdAt"]["timestampValue"] | "";
  if (createdAtStr.isEmpty()) {
    Serial.println(F("[CMD] ⚠ Command missing 'createdAt' — marking expired"));
    markCommandDone(docName, "expired");
    return;
  }

  struct tm tm = {};
  sscanf(createdAtStr.c_str(), "%d-%d-%dT%d:%d:%dZ",
         &tm.tm_year, &tm.tm_mon, &tm.tm_mday,
         &tm.tm_hour, &tm.tm_min, &tm.tm_sec);
  tm.tm_year -= 1900; tm.tm_mon -= 1;
  time_t cmdTime = mktime(&tm);  // UTC

  time_t nowTime; time(&nowTime);
  long ageSec = (long)(nowTime - cmdTime);

  if (ageSec > (long)CMD_EXPIRY_SEC) {
    Serial.printf("[CMD] ⚠ Command '%s' is stale (%ld s) — marking expired\n",
                  cmdType.c_str(), ageSec);
    markCommandDone(docName, "expired");
    return;
  }

  // ── Execute command ──────────────────────────────────────
  Serial.printf("[CMD] ← Executing '%s' (age %ld s)\n", cmdType.c_str(), ageSec);

  String why;   // empty = success; otherwise the reason → resultMessage
  if (cmdType == "motor_on") {
    why = startMotor("app");
    if (why.isEmpty()) gs.motorMode = "manual";   // manual Start takes over from auto
  } else if (cmdType == "motor_off") {
    why = stopMotor("app");
    if (why.isEmpty()) gs.motorMode = "manual";
  } else if (cmdType == "return_to_auto") {
    // M3: only switches the mode. The level-based start/stop comes in M4.
    gs.motorMode = "auto";
    Serial.println(F("[MOT ] Mode → auto (app)"));
  } else {
    why = "unknown command '" + cmdType + "'";
  }
  bool success = why.isEmpty();
  if (!success) Serial.printf("[CMD] ✗ '%s' refused: %s\n", cmdType.c_str(), why.c_str());

  // Values must match Flutter AppConstants: succeeded / failed / expired
  markCommandDone(docName, success ? "succeeded" : "failed", why);
  pushStatus();   // immediate push after executing a command
}

// ── Mark command as executed/expired/rejected ─────────────
void markCommandDone(const String& docName, const String& status, const String& msg) {
  int idx = docName.indexOf("/documents/");
  if (idx < 0) return;
  String rel = docName.substring(idx + 11);

  String body =
    "{\"fields\":{"
      "\"status\":{\"stringValue\":\"" + status + "\"},"
      "\"processedAt\":{\"timestampValue\":\"" + nowISO() + "\"},"
      "\"resultMessage\":{\"stringValue\":\"" + jsonEscape(msg) + "\"}"
    "}}";

  // updateMask — only touch these, leave commandType/createdAt alone
  firestorePatch(rel, body, "status,processedAt,resultMessage");
  Serial.printf("[CMD] ✓ Marked as '%s'\n", status.c_str());
}

// ═══════════════════════════════════════════════════════════
//  SERIAL INTERFACE
// ═══════════════════════════════════════════════════════════
void handleSerial() {
  String inp = Serial.readStringUntil('\n');
  inp.trim();
  String cmd = inp; cmd.toUpperCase();

  if (cmd == "?" || cmd == "HELP") {
    printHelp();

  } else if (cmd == "STATUS") {
    printStatus();

  } else if (cmd == "PUSH") {
    pushStatus();

  } else if (cmd == "AUTH") {
    Serial.print(F("[Auth] Re-authenticating"));
    fbAuth() ? Serial.println(F(" ✓")) : Serial.println(F(" ✗"));

  } else if (cmd == "REG") {
    Serial.print(F("[Reg ] Re-registering device"));
    registerDevice() ? Serial.println(F(" ✓")) : Serial.println(F(" ✗"));

  // ── Water level ────────────────────────────────────────
  } else if (cmd.startsWith("LEVEL ")) {
    int v = constrain(cmd.substring(6).toInt(), 0, 4);
    for (int i = 0; i < 4; i++) gs.f[i] = (i < v);
    gs.level = v;
    Serial.printf("[SIM] Level → %d/4  (%.0f%%)  (F1=%d F2=%d F3=%d F4=%d)\n",
                  v, (v / 4.0f) * 100.0f, gs.f[0], gs.f[1], gs.f[2], gs.f[3]);

  } else if (cmd.startsWith("FLOAT ")) {
    int idx = cmd.substring(6, 7).toInt() - 1;
    int val = cmd.substring(8, 9).toInt();
    if (idx >= 0 && idx < 4) {
      gs.f[idx] = (val != 0);
      calcLevel();
      Serial.printf("[SIM] Float %d → %s  level=%d/4\n",
                    idx+1, gs.f[idx] ? "HIGH" : "LOW", gs.level);
    } else {
      Serial.println(F("[?] FLOAT <1-4> <0|1>"));
    }

  // ── Motor ──────────────────────────────────────────────
  } else if (cmd == "MOTOR ON") {
    String why = startMotor("serial");
    if (!why.isEmpty()) Serial.printf("[MOT ] ✗ Refused: %s\n", why.c_str());

  } else if (cmd == "MOTOR OFF") {
    String why = stopMotor("serial");
    if (!why.isEmpty()) Serial.printf("[MOT ] ✗ Refused: %s\n", why.c_str());

  } else if (cmd == "SIM AMPS AUTO") {
    gs.simAutoAmps = true;
    Serial.println(F("[SIM] Current follows the relay automatically"));

  } else if (cmd == "SIM AMPS MANUAL") {
    gs.simAutoAmps = false;
    Serial.println(F("[SIM] Current only changes with AMPS <value>"));

  } else if (cmd.startsWith("COOLDOWN ")) {
    long sec = cmd.substring(9).toInt();
    if (sec >= 0) {
      gs.cooldownMs = (unsigned long)sec * 1000UL;
      Serial.printf("[SIM] Cooldown → %ld s\n", sec);
    }

  } else if (cmd.startsWith("AMPS ")) {
    gs.amps = cmd.substring(5).toFloat();
    Serial.printf("[SIM] Amps → %.2f A  (confirmed=%s)\n",
                  gs.amps, gs.amps > CT_RUNNING_THRESHOLD ? "YES" : "NO");

  // ── Mode ───────────────────────────────────────────────
  } else if (cmd == "MODE AUTO") {
    gs.motorMode = "auto";   Serial.println(F("[SIM] Mode → auto"));
  } else if (cmd == "MODE MANUAL") {
    gs.motorMode = "manual"; Serial.println(F("[SIM] Mode → manual"));

  // ── Motor state override ───────────────────────────────
  } else if (cmd.startsWith("STATE ")) {
    gs.motorState = inp.substring(6); gs.motorState.toLowerCase(); gs.stateSince = millis();
    if (gs.motorState != "fault") gs.faultReason = "";
    Serial.printf("[SIM] motorState → %s\n", gs.motorState.c_str());

  // ── Inlets ─────────────────────────────────────────────
  } else if (cmd == "INLET1 ON") {
    gs.inlet1 = true;  Serial.println(F("[SIM] Inlet 1 → ACTIVE"));
  } else if (cmd == "INLET1 OFF") {
    gs.inlet1 = false; Serial.println(F("[SIM] Inlet 1 → INACTIVE"));
  } else if (cmd == "INLET2 ON") {
    gs.inlet2 = true;  Serial.println(F("[SIM] Inlet 2 → ACTIVE"));
  } else if (cmd == "INLET2 OFF") {
    gs.inlet2 = false; Serial.println(F("[SIM] Inlet 2 → INACTIVE"));

  } else if (inp.length() > 0) {
    Serial.printf("[?] Unknown: \"%s\"  — type HELP\n", inp.c_str());
  }
}

// ═══════════════════════════════════════════════════════════
//  HELPERS
// ═══════════════════════════════════════════════════════════
void calcLevel() {
  gs.level = 0;
  for (int i = 0; i < 4; i++) if (gs.f[i]) gs.level++;
}

void printStatus() {
  Serial.println(F("\n──────── CURRENT STATE ──────────────────────"));
  Serial.printf( F("  Device : %s\n"),     g_deviceMac.c_str());
  Serial.printf( F("  Floats : F1=%d  F2=%d  F3=%d  F4=%d\n"), gs.f[0], gs.f[1], gs.f[2], gs.f[3]);
  Serial.printf( F("  Level  : %d/4  (%.0f%%)\n"), gs.level, (gs.level / 4.0f) * 100.0f);
  Serial.printf( F("  Motor  : state=%s  mode=%s  amps=%.2fA  confirmed=%s\n"),
                 gs.motorState.c_str(), gs.motorMode.c_str(), gs.amps,
                 gs.amps > CT_RUNNING_THRESHOLD ? "YES" : "NO");
  Serial.printf( F("  Inlet  : I1=%d  I2=%d  combined=%d\n"), gs.inlet1, gs.inlet2, gs.inlet1||gs.inlet2);
  Serial.printf( F("  Alerts : %d active\n"), gs.activeAlertCount);
  Serial.printf( F("  Token  : %s\n"), g_token.isEmpty() ? "NONE — run AUTH" : ("OK (len=" + String(g_token.length()) + ")").c_str());
  Serial.printf( F("  Time   : %s\n"), nowISO().c_str());
  Serial.printf( F("  RSSI   : %d dBm\n"), WiFi.RSSI());
  Serial.println(F("─────────────────────────────────────────────\n"));
}

void printHelp() {
  Serial.println(F("\n──────── SERIAL COMMANDS ─────────────────────────────────────────────"));
  Serial.println(F("  LEVEL <0-4>           Set water level (0=empty 4=full; also sets floats)"));
  Serial.println(F("  FLOAT <1-4> <0|1>     Set individual float switch HIGH/LOW"));
  Serial.println(F("  MOTOR ON / MOTOR OFF  Start / stop motor (same rules as the app)"));
  Serial.println(F("  SIM AMPS AUTO|MANUAL  AUTO: current follows relay; MANUAL: only AMPS sets it"));
  Serial.println(F("  COOLDOWN <sec>        Set cooldown after stop (default 600 s)"));
  Serial.println(F("  AMPS <value>          Override simulated current (e.g. AMPS 3.1)"));
  Serial.println(F("  STATE <string>        Override motorState directly (e.g. STATE cooldown)"));
  Serial.println(F("  MODE AUTO / MANUAL    Set motor mode"));
  Serial.println(F("  INLET1 ON/OFF         Inlet sensor 1"));
  Serial.println(F("  INLET2 ON/OFF         Inlet sensor 2"));
  Serial.println(F("  STATUS                Print current state + token info"));
  Serial.println(F("  PUSH                  Force immediate Firestore push"));
  Serial.println(F("  AUTH                  Re-authenticate Firebase"));
  Serial.println(F("  REG                   Re-register device in Firestore"));
  Serial.println(F("  ? / HELP              Show this list"));
  Serial.println(F("─────────────────────────────────────────────────────────────────────\n"));
}

// ── Timestamps ───────────────────────────────────────────────
// nowISO: current UTC time as "2024-01-01T12:00:00Z"
String nowISO() {
  time_t now; time(&now);
  char buf[25];
  strftime(buf, sizeof(buf), "%Y-%m-%dT%H:%M:%SZ", gmtime(&now));
  return String(buf);
}

// millisToISO: convert a past millis() timestamp to absolute UTC ISO string
String millisToISO(unsigned long startedAtMs) {
  time_t nowT; time(&nowT);
  unsigned long elapsed = (millis() - startedAtMs) / 1000UL;
  time_t startT = nowT - (time_t)elapsed;
  char buf[25];
  strftime(buf, sizeof(buf), "%Y-%m-%dT%H:%M:%SZ", gmtime(&startT));
  return String(buf);
}

// jsonEscape: make a string safe inside a JSON "..." value
String jsonEscape(const String& in) {
  String out; out.reserve(in.length() + 4);
  for (size_t i = 0; i < in.length(); i++) {
    char c = in[i];
    if (c == '"' || c == '\\') { out += '\\'; out += c; }
    else if ((uint8_t)c < 0x20) out += ' ';
    else out += c;
  }
  return out;
}

// urlEncodeMac: "AA:BB:CC:DD:EE:FF" → "AA%3ABB%3ACC%3ADD%3AEE%3AFF"
// Required because colons in Firestore document IDs must be percent-encoded in REST URLs
String urlEncodeMac(const String& mac) {
  String out = mac;
  out.replace(":", "%3A");
  return out;
}

// ═══════════════════════════════════════════════════════════
//  WI-FI PROVISIONING (hotspot + captive portal)
//
//  NVS keys (namespace "aquadrops"):
//    ssid, pass  – home Wi-Fi saved from the setup page
//    lasterr     – message shown on the setup page after a failed join
//  Factory reset (BOOT held 10 s) clears ssid/pass only. The hub keeps
//  its MAC-based device ID, so devices/{id}.ownerId in Firestore is
//  untouched and the owner stays claimed.
// ═══════════════════════════════════════════════════════════

bool loadWifiCreds() {
  prefs.begin(NVS_NAMESPACE, true);
  g_wifiSsid = prefs.getString("ssid", "");
  g_wifiPass = prefs.getString("pass", "");
  prefs.end();
  return !g_wifiSsid.isEmpty();
}

void saveWifiCreds(const String& ssid, const String& pass) {
  prefs.begin(NVS_NAMESPACE, false);
  prefs.putString("ssid", ssid);
  prefs.putString("pass", pass);
  prefs.end();
}

void clearWifiCreds() {
  prefs.begin(NVS_NAMESPACE, false);
  prefs.remove("ssid");
  prefs.remove("pass");
  prefs.remove("lasterr");
  prefs.end();
}

void setLastError(const String& msg) {
  prefs.begin(NVS_NAMESPACE, false);
  prefs.putString("lasterr", msg);
  prefs.end();
}

String takeLastError() {
  prefs.begin(NVS_NAMESPACE, false);
  String e = prefs.getString("lasterr", "");
  if (!e.isEmpty()) prefs.remove("lasterr");
  prefs.end();
  return e;
}

// Join the saved network; false after WIFI_CONNECT_MS.
bool connectSavedWifi() {
  Serial.printf("[WiFi] Connecting to \"%s\"", g_wifiSsid.c_str());
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);   // recover by itself after router drops
  WiFi.begin(g_wifiSsid.c_str(), g_wifiPass.c_str());
  unsigned long start = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - start < WIFI_CONNECT_MS) {
    checkFactoryReset();
    delay(250);
    if ((millis() - start) % 2000 < 250) Serial.print('.');
  }
  Serial.println();
  if (WiFi.status() == WL_CONNECTED) return true;
  Serial.println(F("[WiFi] ✗ Could not join within 30 s"));
  WiFi.disconnect(true);
  return false;
}

// Hold BOOT for RESET_HOLD_MS → forget Wi-Fi and reboot into setup.
void checkFactoryReset() {
  if (digitalRead(RESET_BTN_PIN) == LOW) {
    if (g_btnDownAt == 0) g_btnDownAt = millis();
    if (millis() - g_btnDownAt >= RESET_HOLD_MS) {
      Serial.println(F("\n[Reset] BOOT held 10 s → forgetting Wi-Fi"));
      clearWifiCreds();
      indicateSetupMode();
      delay(500);
      ESP.restart();
    }
  } else {
    g_btnDownAt = 0;
  }
}

// Two short chirps (buzzer) + LED flashes.
void indicateSetupMode() {
  for (int i = 0; i < 2; i++) {
    if (BUZZER_PIN >= 0) digitalWrite(BUZZER_PIN, HIGH);
    if (LED_PIN >= 0)    digitalWrite(LED_PIN, HIGH);
    delay(120);
    if (BUZZER_PIN >= 0) digitalWrite(BUZZER_PIN, LOW);
    if (LED_PIN >= 0)    digitalWrite(LED_PIN, LOW);
    delay(120);
  }
}

String htmlEscape(const String& s) {
  String o; o.reserve(s.length() + 8);
  for (size_t i = 0; i < s.length(); i++) {
    char c = s[i];
    if      (c == '&')  o += F("&amp;");
    else if (c == '<')  o += F("&lt;");
    else if (c == '>')  o += F("&gt;");
    else if (c == '"')  o += F("&quot;");
    else if (c == '\'') o += F("&#39;");
    else o += c;
  }
  return o;
}

// Scan nearby networks into g_scanOptions (buttons on the page).
void scanNetworks() {
  Serial.print(F("[Setup] Scanning Wi-Fi..."));
  int n = WiFi.scanNetworks();
  g_scanOptions = "";
  for (int i = 0; i < n && i < 20; i++) {
    String ssid = WiFi.SSID(i);
    if (ssid.isEmpty()) continue;
    bool dup = false;                         // skip repeated SSIDs
    for (int j = 0; j < i; j++) if (WiFi.SSID(j) == ssid) { dup = true; break; }
    if (dup) continue;
    int rssi = WiFi.RSSI(i);
    const char* bars = rssi > -60 ? "▂▄▆" : rssi > -75 ? "▂▄" : "▂";
    bool locked = WiFi.encryptionType(i) != WIFI_AUTH_OPEN;
    String e = htmlEscape(ssid);
    g_scanOptions += "<button type=button class=n data-s=\"" + e + "\">" + e +
                     "<span>" + String(locked ? "🔒 " : "") + bars + "</span></button>";
  }
  WiFi.scanDelete();
  Serial.printf(" %d found\n", n < 0 ? 0 : n);
}

static String pageHeader() {
  return F("<!DOCTYPE html><html><head><meta charset=utf-8>"
    "<meta name=viewport content='width=device-width,initial-scale=1'>"
    "<title>Aqua Drops Hub Setup</title><style>"
    "body{margin:0;font-family:system-ui,sans-serif;background:#102D4A;color:#102D4A}"
    "header{color:#fff;text-align:center;padding:22px 12px 14px}"
    "header h1{margin:0;font-size:22px}header p{margin:4px 0 0;opacity:.75;font-size:13px}"
    ".c{background:#fff;margin:0 12px 16px;border-radius:14px;padding:18px}"
    "label{display:block;font-size:13px;font-weight:600;margin:12px 0 6px}"
    "input{width:100%;box-sizing:border-box;padding:12px;font-size:16px;border:1px solid #c9d3df;border-radius:9px}"
    ".n{display:flex;justify-content:space-between;width:100%;padding:11px 12px;margin:0 0 6px;"
    "background:#f2f5f9;border:1px solid #e0e6ee;border-radius:9px;font-size:15px;color:#102D4A;text-align:left}"
    ".n span{opacity:.6;font-size:12px}"
    ".b{width:100%;padding:14px;margin-top:16px;background:#102D4A;color:#fff;border:0;border-radius:9px;font-size:16px;font-weight:600}"
    ".l{display:block;text-align:center;margin-top:10px;font-size:13px;color:#102D4A}"
    ".err{background:#fdecec;color:#a32020;padding:12px;border-radius:9px;font-size:14px;margin-bottom:8px}"
    ".ok{text-align:center;font-size:15px;line-height:1.5}"
    ".code{background:#eef3f9;border-radius:9px;padding:12px;text-align:center;margin-bottom:8px}"
    ".code small{display:block;font-size:12px;opacity:.75}"
    ".code b{display:block;font-size:30px;letter-spacing:6px;margin-top:4px;font-family:monospace}"
    "</style></head><body><header><h1>Aqua Drops</h1><p>Hub Wi-Fi setup</p></header>");
}

static String g_portalError;   // shown on the setup page

void handleSetupRoot() {
  String h = pageHeader();
  h += F("<div class=c>");
  if (!g_portalError.isEmpty())
    h += "<div class=err>" + htmlEscape(g_portalError) + "</div>";
  h += "<div class=code><small>Device code — write it down, you need it in the app"
       "</small><b>" + g_claimCode + "</b>"
       "<small style='margin-top:6px'>Device ID: " + WiFi.macAddress() + "</small></div>";
  h += F("<form method=POST action=/save>"
         "<label>Choose your home Wi-Fi</label>");
  h += g_scanOptions.isEmpty() ? String(F("<p style='font-size:13px'>No networks found.</p>"))
                               : g_scanOptions;
  h += F("<a class=l href=/scan>↻ Scan again</a>"
         "<label for=s>Wi-Fi name (SSID)</label>"
         "<input id=s name=ssid maxlength=32 required autocapitalize=none autocorrect=off>"
         "<label for=p>Password</label>"
         "<input id=p name=pass type=password maxlength=63>"
         "<button class=b type=submit>Save</button></form></div>"
         "<script>document.querySelectorAll('.n').forEach(function(b){"
         "b.onclick=function(){document.getElementById('s').value=b.dataset.s;"
         "document.getElementById('p').focus();};});</script></body></html>");
  setupServer.send(200, "text/html", h);
}

void handleSetupScan() {
  scanNetworks();
  setupServer.sendHeader("Location", "/", true);
  setupServer.send(302, "text/plain", "");
}

void handleSetupSave() {
  String ssid = setupServer.arg("ssid");
  String pass = setupServer.arg("pass");
  ssid.trim();
  if (ssid.isEmpty() || ssid.length() > 32 || pass.length() > 63 ||
      (pass.length() > 0 && pass.length() < 8)) {
    g_portalError = "Enter a Wi-Fi name, and a password of 8-63 characters "
                    "(leave it empty only for an open network).";
    handleSetupRoot();
    return;
  }
  saveWifiCreds(ssid, pass);
  String h = pageHeader();
  h += "<div class=c><p class=ok><b>Connecting to \"" + htmlEscape(ssid) + "\"…</b><br><br>"
       "The hub will restart and join your Wi-Fi. This hotspot will disappear.<br><br>"
       "If the password was wrong, the hotspot comes back in about 40 seconds — "
       "reconnect to it to try again.<br><br>"
       "If it does not come back, open the Aqua Drops app, tap <b>Add Hub</b> and enter this device code:</p>"
       "<div class=code><b>" + g_claimCode + "</b></div></div></body></html>";
  setupServer.send(200, "text/html", h);
  Serial.printf("[Setup] Saved Wi-Fi \"%s\" → restarting\n", ssid.c_str());
  delay(1500);                               // let the page reach the phone
  ESP.restart();
}

// Any unknown URL (incl. OS captive-portal probes) → setup page.
void handleSetupRedirect() {
  setupServer.sendHeader("Location", "http://192.168.4.1/", true);
  setupServer.send(302, "text/plain", "");
}

void runSetupPortal(const String& errorMsg) {
  g_portalError = errorMsg;

  WiFi.disconnect(true);
  WiFi.mode(WIFI_AP_STA);                    // STA part needed for scanning
  delay(100);
  String mac = WiFi.macAddress();            // STA MAC = device ID
  mac.replace(":", "");
  String apSsid = String(AP_SSID_PREFIX) + mac.substring(8);   // last 4 hex
  ensureClaimCode();                         // radio is on → esp_random is truly random
  Serial.printf("[Setup] Device code (for Add Hub): %s\n", g_claimCode.c_str());

  scanNetworks();                            // scan before AP starts (more reliable)

  IPAddress apIP(192, 168, 4, 1);
  WiFi.softAPConfig(apIP, apIP, IPAddress(255, 255, 255, 0));
  if (strlen(AP_PASSWORD) >= 8) WiFi.softAP(apSsid.c_str(), AP_PASSWORD);
  else                          WiFi.softAP(apSsid.c_str());

  dnsServer.start(53, "*", apIP);            // captive portal: all names → hub
  setupServer.on("/",     HTTP_GET,  handleSetupRoot);
  setupServer.on("/scan", HTTP_GET,  handleSetupScan);
  setupServer.on("/save", HTTP_POST, handleSetupSave);
  setupServer.onNotFound(handleSetupRedirect);
  setupServer.begin();

  Serial.printf("[Setup] Hotspot \"%s\" open → http://192.168.4.1\n", apSsid.c_str());
  if (!errorMsg.isEmpty()) Serial.printf("[Setup] Last error: %s\n", errorMsg.c_str());
  indicateSetupMode();

  // If Wi-Fi is already saved (e.g. the router was just off), retry it
  // after 5 min with no phone connected, so the hub does not stay stuck here.
  bool haveCreds = !g_wifiSsid.isEmpty();
  unsigned long idleSince = millis(), lastBlink = 0;
  bool led = false;
  for (;;) {
    dnsServer.processNextRequest();
    setupServer.handleClient();
    checkFactoryReset();

    if (LED_PIN >= 0 && millis() - lastBlink > 500) {   // slow blink = setup mode
      lastBlink = millis(); led = !led; digitalWrite(LED_PIN, led);
    }
    if (WiFi.softAPgetStationNum() > 0) idleSince = millis();
    if (haveCreds && millis() - idleSince > 5UL * 60UL * 1000UL) {
      Serial.println(F("[Setup] Idle 5 min with saved Wi-Fi → retrying"));
      ESP.restart();
    }
    delay(2);
  }
}

// ═══════════════════════════════════════════════════════════
//  CLAIM CODE
// ═══════════════════════════════════════════════════════════
// Alphabet without look-alikes (no 0/O, 1/I/L): 31^6 ≈ 887 million codes.
static const char CLAIM_ALPHABET[] = "23456789ABCDEFGHJKMNPQRSTUVWXYZ";

void ensureClaimCode() {
  if (!g_claimCode.isEmpty()) return;
  prefs.begin(NVS_NAMESPACE, false);
  g_claimCode = prefs.getString("claimcode", "");
  if (g_claimCode.length() != 6) {
    g_claimCode = "";
    const size_t n = sizeof(CLAIM_ALPHABET) - 1;
    for (int i = 0; i < 6; i++) g_claimCode += CLAIM_ALPHABET[esp_random() % n];
    prefs.putString("claimcode", g_claimCode);
    Serial.println(F("[Hub ] New device code generated"));
  }
  prefs.end();
}

// Who owns claims/{code} in Firestore?
//   returns the deviceId stored there, "" if the doc does not exist,
//   or "?" on a network/permission error (caller retries later).
String claimOwner(const String& code) {
  String url = "https://firestore.googleapis.com/v1/projects/"
               FB_PROJECT_ID "/databases/(default)/documents/claims/" + code;
  WiFiClientSecure c; c.setInsecure();
  HTTPClient h;
  h.begin(c, url);
  h.addHeader(F("Authorization"), "Bearer " + g_token);
  h.setTimeout(8000);
  int code_ = h.GET();
  String result = "?";
  if (code_ == 404) {
    result = "";
  } else if (code_ == 200) {
    DynamicJsonDocument doc(1024);
    if (!deserializeJson(doc, h.getString()))
      result = doc["fields"]["deviceId"]["stringValue"] | "";
  }
  h.end();
  return result;
}

// claims/{code} → { deviceId }. The app reads this one doc by its ID
// (it cannot list claims) to find the hub, and the rules check it on claim.
// Codes must be unique: the doc is only CREATED if missing. If another hub
// already holds this code, pick a new one (saved to NVS) and try again.
bool publishClaimCode() {
  ensureClaimCode();
  String body =
    "{\"fields\":{"
      "\"deviceId\":{\"stringValue\":\"" + g_deviceMac + "\"}"
    "}}";

  for (int attempt = 0; attempt < 5; attempt++) {
    // 1) Create only if nobody has this code yet.
    if (firestorePatch("claims/" + g_claimCode + "?currentDocument.exists=false", body)) {
      Serial.printf("[Reg ] claims/%s ✓ (new)\n", g_claimCode.c_str());
      return true;
    }
    // 2) Already exists → is it ours (normal reboot) or another hub's?
    String owner = claimOwner(g_claimCode);
    if (owner == g_deviceMac) {
      Serial.printf("[Reg ] claims/%s ✓\n", g_claimCode.c_str());
      return true;
    }
    if (owner == "?" || owner.isEmpty()) {     // network error / odd state → retry later
      Serial.printf("[Reg ] claims/%s ✗ (will retry)\n", g_claimCode.c_str());
      return false;
    }
    // 3) Taken by another hub → new code.
    Serial.printf("[Reg ] ⚠ Code %s already used by %s → new code\n",
                  g_claimCode.c_str(), owner.c_str());
    prefs.begin(NVS_NAMESPACE, false);
    prefs.remove("claimcode");
    prefs.end();
    g_claimCode = "";
    ensureClaimCode();
    Serial.printf("[Hub ] Device code (for Add Hub): %s\n", g_claimCode.c_str());
  }
  return false;
}

// ═══════════════════════════════════════════════════════════
//  MOTOR SEQUENCE (M1)
//
//  idle ─start→ requested ─current seen→ running ─stop→ stopping
//    ↑                │ no current 10 s               │ current gone / 5 s
//    │                ↓                               ↓
//    └──── cooldown ←─┴──────── (fault) ──────── cooldown (cooldownMs) → idle
//
//  • Start refused while requested/running/stopping (already on),
//    in cooldown, or in fault (M2 adds Clear Fault).
//  • "running" only after the CT sensor confirms current.
//  • Relay is a GPIO when RELAY_PIN >= 0; otherwise simulated.
// ═══════════════════════════════════════════════════════════

void setRelay(bool on) {
  gs.relayOn = on;
  if (RELAY_PIN >= 0) {
    pinMode(RELAY_PIN, OUTPUT);
    digitalWrite(RELAY_PIN, (on == RELAY_ACTIVE_HIGH) ? HIGH : LOW);
  }
  if (!on && gs.simAutoAmps) gs.amps = 0.0f;   // SIM: current drops with relay
}

void setMotorState(const String& st) {
  if (gs.motorState == st) return;
  Serial.printf("[MOT ] %s → %s\n", gs.motorState.c_str(), st.c_str());
  gs.motorState = st;
  gs.stateSince = millis();
  pushStatus();                                 // app sees each change at once
}

String startMotor(const char* source) {
  const String& st = gs.motorState;
  if (st == "requested" || st == "running") return "";   // already on → OK (idempotent)
  if (st == "stopping")  return "motor is stopping";
  if (st == "cooldown") {
    unsigned long el = millis() - gs.stateSince;
    unsigned long left = el >= gs.cooldownMs ? 0 : (gs.cooldownMs - el) / 1000UL;
    return "cooldown, " + String(left) + " s left";
  }
  if (st == "fault")     return "motor fault: " + gs.faultReason;
  Serial.printf("[MOT ] Start requested (%s)\n", source);
  gs.faultReason = "";
  setRelay(true);
  setMotorState("requested");
  return "";
}

String stopMotor(const char* source) {
  const String& st = gs.motorState;
  if (st != "requested" && st != "running") return "";   // already off → OK
  Serial.printf("[MOT ] Stop requested (%s)\n", source);
  setRelay(false);
  gs.motorStartedAt = 0;
  setMotorState("stopping");
  return "";
}

void motorFault(const String& reason) {
  Serial.printf("[SAFE] ⚠ Motor fault: %s — relay OFF\n", reason.c_str());
  setRelay(false);
  gs.motorStartedAt = 0;
  gs.faultReason = reason;
  gs.activeAlertCount++;
  setMotorState("fault");
}

void motorTick() {
  unsigned long now = millis();
  unsigned long inState = now - gs.stateSince;
  const String& st = gs.motorState;

  // SIM: current appears a moment after the relay switches on
  if (gs.simAutoAmps && gs.relayOn && gs.amps < CT_RUNNING_THRESHOLD &&
      st == "requested" && inState >= SIM_AMPS_DELAY_MS) {
    gs.amps = SIM_AMPS_RUNNING;
  }

  if (st == "requested") {
    if (gs.amps > CT_RUNNING_THRESHOLD) {
      gs.motorStartedAt = now;
      setMotorState("running");
    } else if (inState > MOTOR_CONFIRM_MS) {
      motorFault("no current within 10 s of start");
    }

  } else if (st == "running") {
    if (now - gs.motorStartedAt > MOTOR_MAX_RUNTIME_MS) {
      motorFault("max runtime exceeded");
    }

  } else if (st == "stopping") {
    if (gs.amps <= CT_RUNNING_THRESHOLD || inState > MOTOR_STOP_MS) {
      if (gs.amps > CT_RUNNING_THRESHOLD)
        Serial.println(F("[MOT ] ⚠ Current still present after relay off"));
      setMotorState("cooldown");
    }

  } else if (st == "cooldown") {
    if (inState >= gs.cooldownMs) setMotorState("idle");
  }
}
