/*
 * ╔═══════════════════════════════════════════════════╗
 * ║   Aqua Drops — Hub Firmware (Test Mode)           ║
 * ║   ESP32 + WiFi + Firebase REST                    ║
 * ║   No LoRa, No Sensors — Serial simulation only    ║
 * ╚═══════════════════════════════════════════════════╝
 *
 * Board   : ESP32 Dev Module
 * Libraries needed (install via Library Manager):
 *   - ArduinoJson  v6.x  (Benoit Blanchon)
 *
 * Serial Monitor: 115200 baud, "Both NL & CR" line ending
 *
 * What this does:
 *   1. Connects to WiFi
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

// ═══════════════════════════════════════════════════════════
//  ★  CONFIGURATION — fill these in before flashing  ★
// ═══════════════════════════════════════════════════════════

#define WIFI_SSID       "YOUR_WIFI_SSID"
#define WIFI_PASS       "YOUR_WIFI_PASSWORD"

// Firebase → Project settings → General → Web API key
#define FB_API_KEY      "YOUR_WEB_API_KEY"
#define FB_PROJECT_ID   "water-level-moinitoring"   // note: typo is in the actual project name

// A Firebase Auth user for the hub device.
// Firebase Console → Authentication → Users → Add user
#define FB_HUB_EMAIL    "hub@aquadrops.com"
#define FB_HUB_PASS     "hub_device_pass_2024"

// ── Safety limits (must match app AppConstants) ─────────────
#define CMD_EXPIRY_SEC         120UL         // 2 minutes
#define MOTOR_MAX_RUNTIME_MS   (2UL * 60UL * 60UL * 1000UL)  // 2 hours
#define CT_RUNNING_THRESHOLD   0.5f          // amps — confirms motor is drawing current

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
};

HubState     gs;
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
void   markCommandDone(const String& docName, const String& status);
void   handleSerial();
void   calcLevel();
void   printStatus();
void   printHelp();
String nowISO();
String millisToISO(unsigned long startedAtMs);
String urlEncodeMac(const String& mac);

// ═══════════════════════════════════════════════════════════
//  SETUP
// ═══════════════════════════════════════════════════════════
void setup() {
  Serial.begin(115200);
  delay(300);

  Serial.println(F("\n╔═══════════════════════════════════╗"));
  Serial.println(F("║  Aqua Drops Hub — Test Mode v1.1  ║"));
  Serial.println(F("╚═══════════════════════════════════╝"));

  // ── WiFi ────────────────────────────────────────────────
  Serial.printf("[WiFi] Connecting to %s", WIFI_SSID);
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASS);
  int tries = 0;
  while (WiFi.status() != WL_CONNECTED && tries < 30) {
    delay(500); Serial.print('.'); tries++;
  }
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println(F("\n[WiFi] ✗ Failed. Restarting..."));
    delay(3000); ESP.restart();
  }
  Serial.printf("\n[WiFi] ✓  IP: %s\n", WiFi.localIP().toString().c_str());

  // ── Capture MAC (use as device ID) ──────────────────────
  g_deviceMac        = WiFi.macAddress();  // "AA:BB:CC:DD:EE:FF"
  g_deviceMacEncoded = urlEncodeMac(g_deviceMac);
  Serial.printf("[Hub ] MAC / Device ID: %s\n", g_deviceMac.c_str());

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

  if (Serial.available())                           handleSerial();
  if (now - t_status >= STATUS_INTERVAL_MS)         { pushStatus();    t_status = now; }
  if (now - t_cmd    >= COMMAND_POLL_MS)             { pollCommands();  t_cmd    = now; }
  if (now - t_token  >= TOKEN_REFRESH_MS)            { Serial.print(F("[Auth] Token refresh")); fbAuth(); t_token = now; }

  // ── Motor max-runtime safety ─────────────────────────────
  if (gs.motorStartedAt > 0 &&
      (now - gs.motorStartedAt) > MOTOR_MAX_RUNTIME_MS) {
    Serial.println(F("[SAFE] ⚠ Motor max runtime exceeded — forcing OFF"));
    gs.motorState    = "fault";
    gs.amps          = 0.0f;
    gs.motorStartedAt = 0;
    gs.activeAlertCount++;
    pushStatus();
  }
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
    String mask = "?";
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
  String body =
    "{\"fields\":{"
      "\"hardwareId\":{\"stringValue\":\"" + g_deviceMac + "\"},"
      "\"ownerId\":{\"stringValue\":\"\"},"          // ← empty = unclaimed, findable by Search Hub
      "\"status\":{\"stringValue\":\"active\"},"
      "\"hubOnline\":{\"booleanValue\":true},"
      "\"firmwareVersion\":{\"stringValue\":\"1.0.1\"},"
      "\"registeredAt\":{\"timestampValue\":\"" + nowISO() + "\"}"
    "}}";

  String docPath = "devices/" + g_deviceMacEncoded;
  bool ok = firestorePatch(docPath, body);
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
    "\"lastSeenAt\":{\"timestampValue\":\""      + now                                                  + "\"}";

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

  // ── Command type (Flutter writes field "type") ──────────
  String cmdType = fields["type"]["stringValue"] | "";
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

  bool success = true;
  if (cmdType == "motor_on") {
    gs.motorState    = "running";
    gs.amps          = 2.4f;   // simulated current
    gs.motorStartedAt = millis();
    Serial.println(F("[CMD] → Motor ON (simulated 2.4 A)"));

  } else if (cmdType == "motor_off") {
    gs.motorState    = "idle";
    gs.amps          = 0.0f;
    gs.motorStartedAt = 0;
    Serial.println(F("[CMD] → Motor OFF"));

  } else {
    Serial.printf("[CMD] Unknown command type: '%s'\n", cmdType.c_str());
    success = false;
  }

  markCommandDone(docName, success ? "executed" : "rejected");
  pushStatus();   // immediate push after executing a command
}

// ── Mark command as executed/expired/rejected ─────────────
void markCommandDone(const String& docName, const String& status) {
  int idx = docName.indexOf("/documents/");
  if (idx < 0) return;
  String rel = docName.substring(idx + 11);

  String body =
    "{\"fields\":{"
      "\"status\":{\"stringValue\":\"" + status + "\"},"
      "\"processedAt\":{\"timestampValue\":\"" + nowISO() + "\"}"
    "}}";

  // updateMask — only touch status and processedAt, leave type/createdAt alone
  firestorePatch(rel, body, "status,processedAt");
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
    gs.motorState     = "running";
    gs.amps           = 2.4f;
    gs.motorStartedAt = millis();
    Serial.println(F("[SIM] Motor ON  (2.4 A) — motorState=running"));

  } else if (cmd == "MOTOR OFF") {
    gs.motorState     = "idle";
    gs.amps           = 0.0f;
    gs.motorStartedAt = 0;
    Serial.println(F("[SIM] Motor OFF — motorState=idle"));

  } else if (cmd.startsWith("AMPS ")) {
    gs.amps = cmd.substring(5).toFloat();
    Serial.printf("[SIM] Amps → %.2f A  (confirmed=%s)\n",
                  gs.amps, gs.amps > CT_RUNNING_THRESHOLD ? "YES" : "NO");

  // ── Mode ───────────────────────────────────────────────
  } else if (cmd == "MODE AUTO")   { gs.motorMode = "auto";   Serial.println(F("[SIM] Mode → auto"));   }
  else if (cmd == "MODE MANUAL")   { gs.motorMode = "manual"; Serial.println(F("[SIM] Mode → manual")); }

  // ── Motor state override ───────────────────────────────
  } else if (cmd.startsWith("STATE ")) {
    gs.motorState = inp.substring(6); gs.motorState.toLowerCase();
    Serial.printf("[SIM] motorState → %s\n", gs.motorState.c_str());

  // ── Inlets ─────────────────────────────────────────────
  } else if (cmd == "INLET1 ON")  { gs.inlet1 = true;  Serial.println(F("[SIM] Inlet 1 → ACTIVE")); }
  else if (cmd == "INLET1 OFF")   { gs.inlet1 = false; Serial.println(F("[SIM] Inlet 1 → INACTIVE")); }
  else if (cmd == "INLET2 ON")    { gs.inlet2 = true;  Serial.println(F("[SIM] Inlet 2 → ACTIVE")); }
  else if (cmd == "INLET2 OFF")   { gs.inlet2 = false; Serial.println(F("[SIM] Inlet 2 → INACTIVE")); }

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
  Serial.println(F("  MOTOR ON / MOTOR OFF  Set motor running/idle (also sets amps)"));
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

// urlEncodeMac: "AA:BB:CC:DD:EE:FF" → "AA%3ABB%3ACC%3ADD%3AEE%3AFF"
// Required because colons in Firestore document IDs must be percent-encoded in REST URLs
String urlEncodeMac(const String& mac) {
  String out = mac;
  out.replace(":", "%3A");
  return out;
}
