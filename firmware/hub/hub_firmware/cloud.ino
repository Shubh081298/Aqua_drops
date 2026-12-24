// ═══════════════════════════════════════════════════════════════════
//  CLOUD — Firebase sign-in, registration, status heartbeat, config,
//  commands, event upload (history / alerts / motorLogs), discovery.
//  Runs only in the Arduino loop. Never switches the relay directly:
//  commands call startMotor()/stopMotor()/clearFault() under the lock.
//
//  Firestore paths (devices/{mac}/...):
//    status/current   written every 5 s and on change (whole doc replaced)
//    config/settings  read every 30 s (hub never writes it)
//    commands/{id}    polled every 3 s; status + processedAt + resultMessage written
//    history/{auto}   every 10 min and on each motorState change
//    alerts/{auto}    created on raise; status "resolved" + resolvedAt on resolve
//    motorLogs/{auto} one per run that reached "running" (+ runAvgAmps / runPeakAmps, 2.6.0)
//    discovery/{nodeIdHex}  nodes heard during scan_start
//    firmware/latest  read on ota_update (see ota.ino)
// ═══════════════════════════════════════════════════════════════════

static const char* FS_BASE = "https://firestore.googleapis.com/v1/projects/" FB_PROJECT_ID "/databases/(default)/documents/";
static int           g_lastHttp  = 0;
static unsigned long g_tokenAt   = 0;
static unsigned long g_lastOk    = 0;      // last successful status write
static String        g_alertDoc[A_COUNT];  // Firestore doc id of each active alert (NVS "ad<n>")

// ── Time ────────────────────────────────────────────────────────────
bool timeSynced() { return time(nullptr) > 1600000000; }

String epochISO(time_t t) {
  char buf[25];
  strftime(buf, sizeof(buf), "%Y-%m-%dT%H:%M:%SZ", gmtime(&t));
  return String(buf);
}
String nowISO() { return epochISO(time(nullptr)); }
String millisISO(unsigned long ms) { return epochISO(time(nullptr) - (time_t)((millis() - ms) / 1000UL)); }

time_t eventEpoch(time_t epoch, uint32_t ms) {
  if (epoch) return epoch;
  return time(nullptr) - (time_t)((millis() - ms) / 1000UL);   // recorded before NTP sync
}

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

// Firestore value builders
static String fsStr(const String& s)  { return "{\"stringValue\":\"" + jsonEscape(s) + "\"}"; }
static String fsInt(long v)           { return "{\"integerValue\":\"" + String(v) + "\"}"; }
static String fsDbl(float v)          { return "{\"doubleValue\":" + String(v, 2) + "}"; }
static String fsDbl3(float v)         { return "{\"doubleValue\":" + String(v, 3) + "}"; }   // 2.7.0 fill speed
static String fsBool(bool v)          { return v ? "{\"booleanValue\":true}" : "{\"booleanValue\":false}"; }
static String fsTime(time_t t)        { return "{\"timestampValue\":\"" + epochISO(t) + "\"}"; }
static String fsNull()                { return "{\"nullValue\":null}"; }

// ── NVS: config cache + local state ─────────────────────────────────
void loadConfigNvs() {
  Preferences p; p.begin(NVS_NAMESPACE, true);
  String m = p.getString("c_mode", gcfg.operatingMode);
  strlcpy(gcfg.operatingMode, m.c_str(), sizeof(gcfg.operatingMode));
  gcfg.minLevelPercent   = p.getInt("c_min", gcfg.minLevelPercent);
  gcfg.maxLevelPercent   = p.getInt("c_max", gcfg.maxLevelPercent);
  gcfg.motorEnabled      = p.getBool("c_en", gcfg.motorEnabled);
  gcfg.cooldownMinutes   = p.getInt("c_cd", gcfg.cooldownMinutes);
  gcfg.levelCount        = p.getInt("c_lc", gcfg.levelCount);
  if (p.getBytesLength("c_lp") == sizeof(gcfg.levelPct)) p.getBytes("c_lp", gcfg.levelPct, sizeof(gcfg.levelPct));
  gcfg.alertLowLevelPct  = p.getInt("c_low", gcfg.alertLowLevelPct);
  gcfg.alertOverloadAmps = p.getFloat("c_ovl", gcfg.alertOverloadAmps);
  gcfg.alertOfflineMin   = p.getInt("c_off", gcfg.alertOfflineMin);
  gcfg.motorPhases       = p.getInt("c_ph", gcfg.motorPhases);
  gcfg.ugEnabled         = p.getBool("c_ug", gcfg.ugEnabled);
  gcfg.beepNodeOffline   = p.getBool("c_bno", gcfg.beepNodeOffline);
  if (p.getBytesLength("c_ugp") == sizeof(gcfg.ugPct)) p.getBytes("c_ugp", gcfg.ugPct, sizeof(gcfg.ugPct));
  gcfg.inletWaitSec      = p.getInt("c_inw", gcfg.inletWaitSec);
  gcfg.maxRunMinutes     = p.getInt("c_mrun", gcfg.maxRunMinutes);
  gcfg.noRiseMinutes     = p.getInt("c_nrise", gcfg.noRiseMinutes);
  gcfg.startGraceSec     = p.getInt("c_grace", gcfg.startGraceSec);
  gcfg.configVersion     = p.getLong("c_ver", 0);
  p.end();
  HubConfig def;
  sanitizeConfig(gcfg, def);                      // an older firmware may have saved e.g. cooldown 0
  Serial.printf("[Cfg ] From flash: mode=%s min=%d%% max=%d%% phases=%d cooldown=%d min UG=%s (v%ld)\n",
                gcfg.operatingMode, gcfg.minLevelPercent, gcfg.maxLevelPercent,
                gcfg.motorPhases, gcfg.cooldownMinutes, gcfg.ugEnabled ? "on" : "off", gcfg.configVersion);
}

void saveConfigNvs(const HubConfig& c) {
  Preferences p; p.begin(NVS_NAMESPACE, false);
  p.putString("c_mode", c.operatingMode);
  p.putInt("c_min", c.minLevelPercent);   p.putInt("c_max", c.maxLevelPercent);
  p.putBool("c_en", c.motorEnabled);      p.putInt("c_cd", c.cooldownMinutes);
  p.putInt("c_lc", c.levelCount);         p.putBytes("c_lp", c.levelPct, sizeof(c.levelPct));
  p.putInt("c_low", c.alertLowLevelPct);  p.putFloat("c_ovl", c.alertOverloadAmps);
  p.putInt("c_off", c.alertOfflineMin);   p.putInt("c_ph", c.motorPhases);
  p.putBool("c_ug", c.ugEnabled);         p.putBytes("c_ugp", c.ugPct, sizeof(c.ugPct));
  p.putBool("c_bno", c.beepNodeOffline);
  p.putInt("c_inw", c.inletWaitSec);
  p.putInt("c_mrun", c.maxRunMinutes);   p.putInt("c_nrise", c.noRiseMinutes);
  p.putInt("c_grace", c.startGraceSec);
  p.putLong("c_ver", c.configVersion);
  p.end();
}

void loadLocalNvs() {
  Preferences p; p.begin(NVS_NAMESPACE, true);
  for (int i = 0; i < 3; i++) gs.cal[i] = p.getFloat(("cal" + String(i + 1)).c_str(), 1.0f);
  gs.nodeId       = p.getUInt("nodeid", 0);
  gs.nodeAddr     = p.getUChar("nodeaddr", 0);
  gs.nodePaired   = gs.nodeId != 0;
  gs.activeAlerts = p.getUShort("alerts", 0);
  for (int i = 0; i < A_COUNT; i++) g_alertDoc[i] = p.getString(("ad" + String(i)).c_str(), "");
  p.end();
  if (gs.nodePaired) Serial.printf("[LoRa] Paired node %s\n", nodeHex(gs.nodeId).c_str());
}

static void saveAlertDoc(int t, const String& id) {
  g_alertDoc[t] = id;
  Preferences p; p.begin(NVS_NAMESPACE, false);
  if (id.isEmpty()) p.remove(("ad" + String(t)).c_str());
  else              p.putString(("ad" + String(t)).c_str(), id);
  p.end();
}

// ── HTTP ────────────────────────────────────────────────────────────
static int httpDo(const char* method, const String& url, const String& body, String* resp) {
  WiFiClientSecure c; c.setInsecure();
  HTTPClient h;
  h.begin(c, url);
  h.setTimeout(8000);
  h.addHeader(F("Content-Type"), F("application/json"));
  if (!g_token.isEmpty()) h.addHeader(F("Authorization"), "Bearer " + g_token);
  int code = h.sendRequest(method, body);
  if (resp && code > 0) *resp = h.getString();
  h.end();
  g_lastHttp = code;
  if (code == 401) g_token = "";              // expired → sign in again
  return code;
}

bool fbAuth() {
  String body = String("{\"email\":\"") + FB_HUB_EMAIL + "\",\"password\":\"" + FB_HUB_PASS +
                "\",\"returnSecureToken\":true}";
  String saved = g_token; g_token = "";       // no Bearer on the sign-in call
  String resp;
  int code = httpDo("POST", F("https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=" FB_API_KEY), body, &resp);
  if (code == 200) {
    JsonDocument d;
    if (!deserializeJson(d, resp)) {
      g_token   = d["idToken"].as<String>();
      g_tokenAt = millis();
      Serial.println(F("[Auth] ✓ Signed in"));
      return true;
    }
  }
  Serial.printf("[Auth] ✗ HTTP %d\n", code);
  g_token = saved.isEmpty() ? "" : saved;
  return false;
}

// PATCH a document. fieldMask = "a,b,c" → only those fields (others untouched).
bool firestorePatch(const String& docPath, const String& body, const String& fieldMask) {
  String url = String(FS_BASE) + docPath;
  if (!fieldMask.isEmpty()) {
    String q = (docPath.indexOf('?') >= 0) ? "&" : "?";
    int s = 0, e;
    while ((e = fieldMask.indexOf(',', s)) != -1) { q += "updateMask.fieldPaths=" + fieldMask.substring(s, e) + "&"; s = e + 1; }
    q += "updateMask.fieldPaths=" + fieldMask.substring(s);
    url += q;
  }
  return httpDo("PATCH", url, body, nullptr) == 200;
}

// POST a new document with an auto ID into a collection. outName = new doc id.
bool firestoreCreate(const String& collPath, const String& body, String* outName) {
  String resp;
  int code = httpDo("POST", String(FS_BASE) + collPath, body, outName ? &resp : nullptr);
  if (code != 200) return false;
  if (outName) {
    JsonDocument d;
    if (!deserializeJson(d, resp)) {
      String name = d["name"].as<String>();
      *outName = name.substring(name.lastIndexOf('/') + 1);
    }
  }
  return true;
}

int firestoreGet(const String& docPath, String& out) {
  return httpDo("GET", String(FS_BASE) + docPath, "", &out);
}

String devPath() { return "devices/" + g_deviceMacEncoded; }

// ── Registration: devices/{mac} + claims/{code} ─────────────────────
bool registerDevice() {
  String ts = nowISO();
  String createBody = "{\"fields\":{"
    "\"hardwareId\":"      + fsStr(g_deviceMac) + ","
    "\"ownerId\":{\"stringValue\":\"\"},"        // unclaimed; never written again
    "\"status\":{\"stringValue\":\"active\"},"
    "\"hubOnline\":"       + fsBool(false) + ","
    "\"firmwareVersion\":" + fsStr(FW_VERSION) + ","
    "\"registeredAt\":{\"timestampValue\":\"" + ts + "\"},"
    "\"createdAt\":{\"timestampValue\":\"" + ts + "\"}}}";
  bool ok = firestorePatch(devPath() + "?currentDocument.exists=false", createBody);
  if (!ok) {   // already exists → refresh only these fields, ownerId untouched
    String upd = "{\"fields\":{\"hardwareId\":" + fsStr(g_deviceMac) +
                 ",\"firmwareVersion\":" + fsStr(FW_VERSION) + "}}";
    ok = firestorePatch(devPath(), upd, "hardwareId,firmwareVersion");
  }
  if (ok) ok = publishClaimCode();
  g_registered = ok;
  Serial.printf("[Reg ] %s devices/%s\n", ok ? "✓" : "✗ (retry in 30 s)", g_deviceMac.c_str());
  return ok;
}

// "" = claims/{code} missing, "?" = error, else the deviceId stored there.
String claimOwner(const String& code) {
  String resp;
  int c = firestoreGet("claims/" + code, resp);
  if (c == 404) return "";
  if (c != 200) return "?";
  JsonDocument d;
  if (deserializeJson(d, resp)) return "?";
  return d["fields"]["deviceId"]["stringValue"] | "";
}

bool publishClaimCode() {
  for (int attempt = 0; attempt < 5; attempt++) {
    ensureClaimCode();
    String body = "{\"fields\":{\"deviceId\":" + fsStr(g_deviceMac) + "}}";
    if (firestorePatch("claims/" + g_claimCode + "?currentDocument.exists=false", body)) return true;
    String owner = claimOwner(g_claimCode);
    if (owner == g_deviceMac) return true;
    if (owner == "?" || owner.isEmpty()) return false;
    Serial.printf("[Reg ] ⚠ Code %s used by another hub → new code\n", g_claimCode.c_str());
    forgetClaimCode();
    ensureClaimCode();
    Serial.printf("[Hub ] Device code: %s\n", g_claimCode.c_str());
  }
  return false;
}

// ── devices/{mac}: hubOnline + firmwareVersion mirror (mask, never ownerId) ──
bool mirrorDevice(bool online) {
  String b = "{\"fields\":{\"hubOnline\":" + fsBool(online) +
             ",\"firmwareVersion\":" + fsStr(FW_VERSION) + "}}";
  return firestorePatch(devPath(), b, "hubOnline,firmwareVersion");
}

void cloudMarkOffline() {
  firestorePatch(devPath() + "/status/current", "{\"fields\":{\"hubOnline\":" + fsBool(false) + "}}", "hubOnline");
  mirrorDevice(false);
}

// ── Status heartbeat ────────────────────────────────────────────────
bool pushStatus() {
  LOCK();
  HubState s = gs;
  int phases = (gcfg.motorPhases == 3) ? 3 : 1;
  unsigned long cd = cooldownMs();
  bool scanning = millis() < gs.scanUntil;
  gs.statusDirty = false;
  UNLOCK();

  bool confirmed = false;
  if (phases == 1) confirmed = s.ct[0] > CT_RUNNING_A;
  else             confirmed = s.ct[0] > CT_RUNNING_A && s.ct[1] > CT_RUNNING_A && s.ct[2] > CT_RUNNING_A;

  String ct = "{\"arrayValue\":{\"values\":[";
  for (int i = 0; i < phases; i++) { if (i) ct += ","; ct += fsDbl(s.ct[i]); }
  ct += "]}}";

  // motor health (motor_health.ino). null = not known yet.
  auto pctOrNull = [](float v) { return v < 0 ? fsNull() : fsDbl(v); };
  String basePh = fsNull();
  if (phases == 3 && s.hLearnN) {
    basePh = "{\"arrayValue\":{\"values\":[";
    for (int i = 0; i < 3; i++) { if (i) basePh += ","; basePh += fsDbl(s.hBasePh[i]); }
    basePh += "]}}";
  }

  String b = "{\"fields\":{"
    "\"waterLevelPercent\":"     + fsInt(s.levelPercent) + ","
    "\"levelValidity\":"         + fsStr(s.validity) + ","
    "\"motorState\":"            + fsStr(MOTOR_ST_NAME[s.motor]) + ","
    "\"motorMode\":"             + fsStr(s.autoMode ? "auto" : "manual") + ","
    "\"hubOnline\":"             + fsBool(true) + ","
    "\"wifiRssi\":"              + fsInt(WiFi.RSSI()) + ","
    "\"nodeRssi\":"              + (s.haveNodePkt ? fsInt(s.nodeRssi) : fsNull()) + ","
    "\"nodeSnr\":"               + (s.haveNodePkt ? fsDbl(roundf(s.nodeSnr * 10) / 10) : fsNull()) + ","
    "\"nodePaired\":"            + fsBool(s.nodePaired) + ","
    "\"inletFlowDetected\":"     + fsBool(s.inlet1 || s.inlet2) + ","
    "\"motorConfirmedRunning\":" + fsBool(confirmed) + ","
    "\"motorCurrentAmps\":"      + fsDbl(s.ampsMax) + ","
    "\"ctAmps\":"                + ct + ","
    "\"motorPhases\":"           + fsInt(phases) + ","
    "\"activeAlertCount\":"      + fsInt(__builtin_popcount(s.activeAlerts)) + ","
    "\"motorStateSince\":{\"timestampValue\":\"" + millisISO(s.stateSince) + "\"},"
    "\"cooldownSeconds\":"       + fsInt(cd / 1000UL) + ","
    "\"faultReason\":"           + fsStr(s.faultReason) + ","
    "\"scanActive\":"            + fsBool(scanning) + ","
    "\"ugTankLevelPercent\":"    + fsInt(s.ugPercent) + ","
    "\"firmwareVersion\":"       + fsStr(FW_VERSION) + ","
    "\"otaState\":"              + fsStr(s.otaState) + ","
    "\"otaProgress\":"           + fsInt(s.otaProgress) + ","
    "\"otaTargetVersion\":"      + fsStr(s.otaTarget) + ","
    "\"otaMessage\":"            + fsStr(s.otaMsg) + ","
    "\"ugTankLevelValidity\":"   + fsStr(s.ugValidity) + ","
    "\"highestFloatSeen\":"      + fsInt(s.highestFloat) + ","
    "\"motorHealth\":"           + fsStr(HEALTH_NAME[s.health]) + ","
    "\"motorHealthReason\":"     + fsStr(s.healthReason) + ","
    "\"currentImbalancePct\":"   + (phases == 3 ? pctOrNull(s.hImbPct) : fsNull()) + ","
    "\"runCurrentVsBaselinePct\":" + pctOrNull(s.hVsBasePct) + ","
    "\"baselineAmps\":"          + (s.hLearnN ? fsDbl(s.hBase) : fsNull()) + ","
    "\"baselineAmpsPhases\":"    + basePh + ","
    "\"baselineRunsLearned\":"   + fsInt(s.hLearnN) + ","
    "\"inletWetSince\":"         + (s.inletWetSince && timeSynced() ? fsTime(time(nullptr) - (time_t)((millis() - s.inletWetSince) / 1000UL)) : fsNull()) + ","
    "\"fillMinutesPerPercent\":" + (s.msPerPct ? fsDbl3(s.msPerPct / 60000.0f) : fsNull()) + ","
    "\"lastSeenAt\":{\"timestampValue\":\"" + nowISO() + "\"}";
  if (s.motor == M_RUNNING && s.motorStartedAt)
    b += ",\"motorRunningSince\":{\"timestampValue\":\"" + millisISO(s.motorStartedAt) + "\"}";
  b += "}}";

  bool ok = firestorePatch(devPath() + "/status/current", b);   // no mask: whole doc replaced
  static unsigned long lastLog = 0;
  if (!ok) {
    Serial.printf("[Push] ✗ status write failed (HTTP %d)\n", g_lastHttp);
    LOCK(); gs.statusDirty = true; UNLOCK();
  } else if (millis() - lastLog > 60000UL) {
    lastLog = millis();
    Serial.printf("[Push] ✓ level=%d%% (%s) motor=%s %s amps=%.2f alerts=%d\n",
                  s.levelPercent, s.validity, MOTOR_ST_NAME[s.motor], s.autoMode ? "auto" : "manual",
                  s.ampsMax, __builtin_popcount(s.activeAlerts));
  }
  return ok;
}

// ── Config: devices/{mac}/config/settings ───────────────────────────
static float fsNum(JsonVariantConst f, float def) {
  if (f["integerValue"].is<const char*>()) return atol(f["integerValue"].as<const char*>());
  if (f["doubleValue"].is<float>())        return f["doubleValue"].as<float>();
  return def;
}

static bool cfgEqual(const HubConfig& a, const HubConfig& b) {
  return !strcmp(a.operatingMode, b.operatingMode) && a.minLevelPercent == b.minLevelPercent &&
         a.maxLevelPercent == b.maxLevelPercent && a.motorEnabled == b.motorEnabled &&
         a.cooldownMinutes == b.cooldownMinutes && a.levelCount == b.levelCount &&
         !memcmp(a.levelPct, b.levelPct, sizeof(a.levelPct)) &&
         a.alertLowLevelPct == b.alertLowLevelPct && a.alertOverloadAmps == b.alertOverloadAmps &&
         a.alertOfflineMin == b.alertOfflineMin && a.motorPhases == b.motorPhases &&
         a.ugEnabled == b.ugEnabled && !memcmp(a.ugPct, b.ugPct, sizeof(a.ugPct)) &&
         a.beepNodeOffline == b.beepNodeOffline &&
         a.inletWaitSec == b.inletWaitSec && a.maxRunMinutes == b.maxRunMinutes &&
         a.noRiseMinutes == b.noRiseMinutes && a.startGraceSec == b.startGraceSec &&
         a.configVersion == b.configVersion;
}

// 2.6.1: did the owner acknowledge or resolve one of our active alerts in the app?
void checkAlertsInApp() {
  for (int t = 0; t < A_COUNT; t++) {
    LOCK(); bool on = gs.activeAlerts & (1 << t); UNLOCK();
    if (!on || g_alertDoc[t].isEmpty()) continue;
    String id = g_alertDoc[t], resp;
    int code = firestoreGet(devPath() + "/alerts/" + id, resp);
    if (code != 200) continue;
    JsonDocument f; f["fields"]["status"] = true;
    JsonDocument d;
    if (deserializeJson(d, resp, DeserializationOption::Filter(f))) continue;
    const char* st = d["fields"]["status"]["stringValue"] | "active";
    bool resolved = !strcmp(st, "resolved");
    if (!resolved && strcmp(st, "acknowledged")) continue;
    LOCK();
    bool still = (gs.activeAlerts & (1 << t)) && g_alertDoc[t] == id;
    if (still) alertSeenInApp((AlertType)t, resolved, millis());
    UNLOCK();
    if (still && resolved) saveAlertDoc(t, "");   // its doc is closed; a new alert gets a new doc
  }
}

void pollConfig() {
  String resp;
  int code = firestoreGet(devPath() + "/config/settings", resp);
  if (code != 200) return;                         // 404 = owner never saved settings → keep defaults
  JsonDocument d;
  if (deserializeJson(d, resp)) return;
  JsonVariantConst f = d["fields"];

  LOCK(); HubConfig n = gcfg; UNLOCK();
  const char* mode = f["operatingMode"]["stringValue"] | n.operatingMode;
  strlcpy(n.operatingMode, mode, sizeof(n.operatingMode));
  n.minLevelPercent   = (int)fsNum(f["minLevelPercent"], n.minLevelPercent);
  n.maxLevelPercent   = (int)fsNum(f["maxLevelPercent"], n.maxLevelPercent);
  if (f["motorEnabled"]["booleanValue"].is<bool>()) n.motorEnabled = f["motorEnabled"]["booleanValue"];
  n.cooldownMinutes   = (int)fsNum(f["cooldownMinutes"], n.cooldownMinutes);
  JsonArrayConst lp   = f["levelPercentages"]["arrayValue"]["values"];
  if (!lp.isNull() && lp.size() > 0) {
    n.levelCount = min((int)lp.size(), 5);
    for (int i = 0; i < 5; i++) n.levelPct[i] = (i < n.levelCount) ? (int)fsNum(lp[i], 100) : 100;
  }
  n.alertLowLevelPct  = (int)fsNum(f["alertLowLevelPct"], n.alertLowLevelPct);
  n.alertOverloadAmps = fsNum(f["alertMotorOverloadAmps"], n.alertOverloadAmps);
  n.alertOfflineMin   = (int)fsNum(f["alertOfflineMinutes"], n.alertOfflineMin);
  int ph              = (int)fsNum(f["motorPhases"], n.motorPhases);
  n.motorPhases       = (ph == 3) ? 3 : 1;
  // UG floats belong to the "UG tank" water source only (2.6.1): monitoring is on
  // only when ugTankEnabled AND sourceType == "ug_tank". A missing sourceType is
  // the app's default (open_well) → off. So an old UG setting left on after the
  // owner picked another source can't stop the motor on "UG tank empty".
  {
    bool ugOn = f["ugTankEnabled"]["booleanValue"].is<bool>() ? (bool)f["ugTankEnabled"]["booleanValue"] : n.ugEnabled;
    n.ugEnabled = ugSourceActive(ugOn, f["sourceType"]["stringValue"] | "open_well");
  }
  // 2.6.3: owner can switch off the node-offline beep (missing field = beep, as before)
  if (f["buzzerNodeOffline"]["booleanValue"].is<bool>()) n.beepNodeOffline = (bool)f["buzzerNodeOffline"]["booleanValue"];
  JsonArrayConst up   = f["ugLevelPercentages"]["arrayValue"]["values"];
  if (!up.isNull() && up.size() == 3) {             // exactly 3 floats, else keep 20/50/100
    int a = (int)fsNum(up[0], 20), b = (int)fsNum(up[1], 50), c = (int)fsNum(up[2], 100);
    if (0 < a && a < b && b < c && c <= 100) { n.ugPct[0] = a; n.ugPct[1] = b; n.ugPct[2] = c; }
  }
  n.inletWaitSec      = (int)fsNum(f["inletWaitSeconds"], n.inletWaitSec);   // 0 = rule off
  n.maxRunMinutes     = (int)fsNum(f["maxRunMinutes"], n.maxRunMinutes);
  n.noRiseMinutes     = (int)fsNum(f["noRiseMinutes"], n.noRiseMinutes);      // 0 = automatic
  n.startGraceSec     = (int)fsNum(f["startGraceSeconds"], n.startGraceSec);
  n.configVersion     = (long)fsNum(f["configVersion"], n.configVersion);

  LOCK();
  sanitizeConfig(n, gcfg);                         // bad values keep the previous setting
  bool changed = !cfgEqual(n, gcfg);
  bool modeChanged = strcmp(n.operatingMode, gcfg.operatingMode) != 0;
  bool phasesChanged = n.motorPhases != gcfg.motorPhases;
  if (changed) {
    gcfg = n;
    if (modeChanged) gs.autoMode = strcmp(n.operatingMode, "manual") != 0;
    if (phasesChanged) forgetLearned();            // other motor wiring → relearn the normal current
    gs.statusDirty = true;
  }
  UNLOCK();
  if (changed) {
    saveConfigNvs(n);
    Serial.printf("[Cfg ] Applied v%ld: mode=%s min=%d%% max=%d%% enabled=%d cooldown=%d min phases=%d overload=%.1f A UG=%s %d/%d/%d%% inlet wait=%d s\n",
                  n.configVersion, n.operatingMode, n.minLevelPercent, n.maxLevelPercent,
                  n.motorEnabled, n.cooldownMinutes, n.motorPhases, n.alertOverloadAmps,
                  n.ugEnabled ? "on" : "off", n.ugPct[0], n.ugPct[1], n.ugPct[2], n.inletWaitSec);
    Serial.printf("[Cfg ]   max run=%d min, no-rise=%s, start grace=%d s, node-offline beep %s\n", n.maxRunMinutes,
                  n.noRiseMinutes ? (String(n.noRiseMinutes) + " min").c_str() : "auto", n.startGraceSec,
                  n.beepNodeOffline ? "on" : "off");
  }
}

// ── Commands ────────────────────────────────────────────────────────
void markCommandDone(const String& docName, const char* status, const String& msg) {
  int idx = docName.indexOf("/documents/");
  if (idx < 0) return;
  String b = "{\"fields\":{\"status\":" + fsStr(status) +
             ",\"processedAt\":{\"timestampValue\":\"" + nowISO() + "\"}" +
             ",\"resultMessage\":" + fsStr(msg) + "}}";
  firestorePatch(docName.substring(idx + 11), b, "status,processedAt,resultMessage");
  Serial.printf("[CMD ] → %s%s%s\n", status, msg.isEmpty() ? "" : ": ", msg.c_str());
}

String runPairNode(const String& hex) {
  uint32_t id = strtoul(hex.c_str(), nullptr, 16);
  if (hex.isEmpty() || id == 0) return "nodeId missing";
  LOCK();
  gs.pairNodeId = id; gs.pairTries = 0; gs.pairNextMs = 0; gs.pairState = 1;
  UNLOCK();
  unsigned long until = millis() + PAIR_TRIES * PAIR_RETRY_MS + 1500UL;
  uint8_t st = 1;
  while (millis() < until) {
    esp_task_wdt_reset();
    delay(50);
    LOCK(); st = gs.pairState; UNLOCK();
    if (st != 1) break;
  }
  LOCK(); if (gs.pairState == 1) gs.pairState = 3; st = gs.pairState; uint8_t addr = gs.nodeAddr; UNLOCK();
  if (st != 2) return "node did not answer";
  String b = "{\"fields\":{\"paired\":" + fsBool(true) + ",\"pairedNodeId\":" + fsStr(nodeHex(id)) +
             ",\"pairedNodeAddr\":" + fsInt(addr) + "}}";
  firestorePatch(devPath(), b, "paired,pairedNodeId,pairedNodeAddr");
  // The paired node no longer belongs in the "Nodes found" list (2.6.1).
  int dc = httpDo("DELETE", String(FS_BASE) + devPath() + "/discovery/" + nodeHex(id), "", nullptr);
  if (dc != 200) Serial.printf("[LoRa] discovery/%s not removed (HTTP %d)\n", nodeHex(id).c_str(), dc);
  return "";
}

void pollCommands() {
  String url = String(FS_BASE) + devPath() + ":runQuery";
  const char* q = "{\"structuredQuery\":{\"from\":[{\"collectionId\":\"commands\"}],"
    "\"where\":{\"fieldFilter\":{\"field\":{\"fieldPath\":\"status\"},\"op\":\"EQUAL\",\"value\":{\"stringValue\":\"pending\"}}},"
    "\"orderBy\":[{\"field\":{\"fieldPath\":\"createdAt\"},\"direction\":\"ASCENDING\"}],\"limit\":1}}";
  String resp;
  if (httpDo("POST", url, q, &resp) != 200) return;
  JsonDocument d;
  if (deserializeJson(d, resp) || !d[0]["document"].is<JsonObject>()) return;

  JsonObject doc    = d[0]["document"];
  JsonObject fields = doc["fields"];
  String docName    = doc["name"].as<String>();
  String cmd        = fields["commandType"]["stringValue"] | "";
  if (cmd.isEmpty()) cmd = fields["type"]["stringValue"] | "";

  // Expiry (safety): never run a command older than 2 minutes.
  String created = fields["createdAt"]["timestampValue"] | "";
  struct tm tm = {};
  if (created.isEmpty() || sscanf(created.c_str(), "%d-%d-%dT%d:%d:%d",
        &tm.tm_year, &tm.tm_mon, &tm.tm_mday, &tm.tm_hour, &tm.tm_min, &tm.tm_sec) != 6) {
    markCommandDone(docName, "expired", "no createdAt");
    return;
  }
  tm.tm_year -= 1900; tm.tm_mon -= 1;
  long age = (long)(time(nullptr) - mktime(&tm));    // TZ is UTC (configTime(0,0))
  String tw;
  CmdVerdict cv = commandCheck(cmd, timeSynced(), age, tw);   // no clock → only motor_off
  if (cv == CMD_EXPIRED) { markCommandDone(docName, "expired", tw); return; }
  if (cv == CMD_FAILED)  { buzz(BZ_REFUSED); markCommandDone(docName, "failed", tw); return; }

  Serial.printf("[CMD ] ← %s (age %ld s)\n", cmd.c_str(), age);
  String why;
  if (cmd == "motor_on") {
    LOCK(); why = startMotor("app"); if (why.isEmpty()) gs.autoMode = false; UNLOCK();
  } else if (cmd == "motor_off") {
    LOCK(); why = stopMotor("app"); gs.autoMode = false; gs.autoLowSince = 0; UNLOCK();
  } else if (cmd == "return_to_auto") {
    LOCK();
    if (statusOnly()) why = "status-only mode";
    else { gs.autoMode = true; gs.statusDirty = true; }
    UNLOCK();
  } else if (cmd == "motor_fault_clear") {
    LOCK(); why = clearFault(); UNLOCK();
  } else if (cmd == "baseline_reset") {           // motor health: learn the normal current again
    LOCK(); healthReset(); UNLOCK();
  } else if (cmd == "scan_start") {
    LOCK(); gs.scanUntil = millis() + SCAN_DURATION_MS; g_discN = 0; gs.statusDirty = true; UNLOCK();
    Serial.println(F("[LoRa] Discovery scan 30 s"));
  } else if (cmd == "pair_node") {
    why = runPairNode(fields["nodeId"]["stringValue"] | "");
  } else if (cmd == "link_test_start") {          // 2.6.2: 60 s radio link check
    LOCK(); why = linkTestStart(millis()); LinkTest lt = g_link; UNLOCK();
    if (why.isEmpty()) writeLinkTestRunning(lt);
    else               writeLinkTestRefused(why);
  } else if (cmd == "ota_update") {
    why = runOtaUpdate(docName);                   // marks the command itself once the download starts
    if (why.isEmpty()) return;
  } else {
    why = "unknown command";
  }
  if (!why.isEmpty()) buzz(BZ_REFUSED);
  markCommandDone(docName, why.isEmpty() ? "succeeded" : "failed", why);
  LOCK(); gs.statusDirty = true; UNLOCK();
}

// ── Event upload (oldest first; kept in flash while offline, see evqueue.ino) ──
// t = event time; approx = time is a best guess (hub restarted before it had the time).
// returns true when the event can be removed (done, or permanently refused)
static bool uploadEvent(const HubEvent& e, time_t t, bool approx) {
  String p = devPath();
  bool ok = false;
  String ap = approx ? String(",\"timeApprox\":") + fsBool(true) : String("");

  if (e.kind == EV_HISTORY) {
    String b = "{\"fields\":{"
      "\"timestamp\":"         + fsTime(t) + ","
      "\"waterLevelPercent\":" + fsInt(e.level) + ","
      "\"levelValidity\":"     + fsStr(e.validity) + ","
      "\"motorState\":"        + fsStr(MOTOR_ST_NAME[e.motorSt]) + ","
      "\"motorCurrentAmps\":"  + fsDbl(e.amps) + ","
      "\"nodeRssi\":"          + (e.nodeHeard ? fsInt(e.nodeRssi) : fsNull()) + ","
      "\"nodeSnr\":"           + (e.nodeHeard ? fsDbl(roundf(e.nodeSnr * 10) / 10) : fsNull()) + ","
      "\"inletFlowDetected\":" + fsBool(e.inlet) + ap + "}}";
    ok = firestoreCreate(p + "/history", b);

  } else if (e.kind == EV_ALERT_RAISE) {
    String b = "{\"fields\":{"
      "\"alertType\":"         + fsStr(ALERT_NAME[e.alert]) + ","
      "\"status\":"            + fsStr("active") + ","
      "\"createdAt\":"         + fsTime(t) + ","
      "\"message\":"           + fsStr(e.text) + ","
      "\"waterLevelPercent\":" + fsInt(e.level) + ","      // app AlertModel reads these two
      "\"motorCurrentAmps\":"  + fsDbl(e.amps) + ","
      "\"level\":"             + fsInt(e.level) + ","
      "\"motorAmps\":"         + fsDbl(e.amps) + ap + "}}";
    String id;
    ok = firestoreCreate(p + "/alerts", b, &id);
    if (ok) saveAlertDoc(e.alert, id);

  } else if (e.kind == EV_ALERT_RESOLVE) {
    if (g_alertDoc[e.alert].isEmpty()) return true;
    String b = "{\"fields\":{\"status\":" + fsStr("resolved") + ",\"resolvedAt\":" + fsTime(t) + "}}";
    ok = firestorePatch(p + "/alerts/" + g_alertDoc[e.alert], b, "status,resolvedAt");
    if (ok || g_lastHttp == 404) { saveAlertDoc(e.alert, ""); ok = true; }

  } else if (e.kind == EV_MOTOR_LOG) {
    time_t t0 = t - (time_t)((e.ms - e.ms2) / 1000UL);    // a run never spans a reboot
    String b = "{\"fields\":{"
      "\"startedAt\":"       + fsTime(t0) + ","
      "\"endedAt\":"         + fsTime(t) + ","
      "\"durationSeconds\":" + fsInt((e.ms - e.ms2) / 1000UL) + ","
      "\"startedBy\":"       + fsStr(e.text2) + ","
      "\"endedBy\":"         + fsStr(e.text) + ","
      "\"startLevel\":"      + fsInt(e.level2) + ","
      "\"endLevel\":"        + fsInt(e.level) + ","
      "\"peakCurrentAmps\":" + fsDbl(e.amps) +
      (e.runAvg > 0 ? ",\"runAvgAmps\":" + fsDbl(e.runAvg) + ",\"runPeakAmps\":" + fsDbl(e.runPeak) : String("")) +
      ",\"waterArrivalSeconds\":" + (e.waterArrivalS >= 0 ? fsInt(e.waterArrivalS) : fsNull()) +
      ",\"fillSeconds\":"         + (e.fillS >= 0 ? fsInt(e.fillS) : fsNull()) +
      ap + "}}";
    ok = firestoreCreate(p + "/motorLogs", b);
  }

  if (ok) return true;
  // 4xx other than 401/408/429 = will never succeed (e.g. blocked by rules) → drop it
  if (g_lastHttp >= 400 && g_lastHttp < 500 && g_lastHttp != 401 && g_lastHttp != 408 && g_lastHttp != 429) {
    Serial.printf("[Evt ] ✗ dropped (HTTP %d)\n", g_lastHttp);
    return true;
  }
  return false;
}

void drainEvents() {
  if (g_evqOk) {                                  // normal: events wait in flash
    for (int i = 0; i < 4; i++) {
      HubEvent e; time_t t; bool approx;
      if (!evqPeek(e, t, approx)) return;
      if (!uploadEvent(e, t, approx)) return;     // network trouble → try later, keep order
      evqPop();
    }
    return;
  }
  for (int i = 0; i < 4; i++) {                   // fallback: no flash queue → RAM ring
    LOCK();
    if (g_evCount == 0) { UNLOCK(); return; }
    HubEvent e = g_ev[g_evHead];
    int head = g_evHead;
    UNLOCK();
    if (!uploadEvent(e, eventEpoch(e.epoch, e.ms), false)) return;
    LOCK();
    if (g_evHead == head && g_evCount > 0) { g_evHead = (g_evHead + 1) % EVENT_RING; g_evCount--; }
    UNLOCK();
  }
}

// ── Link check result: devices/{id}/linkTest/current (one doc, replaced each time) ──
static String linkPath() { return devPath() + "/linkTest/current"; }
static String fsTimeOrNull(time_t t) { return t ? fsTime(t) : fsNull(); }

void writeLinkTestRunning(const LinkTest& lt) {
  String b = "{\"fields\":{"
    "\"state\":"     + fsStr("running") + ","
    "\"startedAt\":" + fsTimeOrNull(lt.startEpoch) + ","
    "\"endedAt\":"   + fsNull() + ","
    "\"nodeId\":"    + fsStr(nodeHex(lt.nodeId)) + ","
    "\"windowSeconds\":" + fsInt(LINK_TEST_MS / 1000) + "}}";
  if (!firestorePatch(linkPath(), b)) Serial.printf("[Link] ✗ running write failed (HTTP %d)\n", g_lastHttp);
}

void writeLinkTestRefused(const String& why) {
  LOCK(); bool paired = gs.nodePaired; uint32_t id = gs.nodeId; UNLOCK();
  String b = "{\"fields\":{"
    "\"state\":"     + fsStr("refused") + ","
    "\"reason\":"    + fsStr(why) + ","
    "\"startedAt\":" + fsTimeOrNull(epochNow()) + ","
    "\"endedAt\":"   + fsTimeOrNull(epochNow()) + ","
    "\"nodeId\":"    + (paired ? fsStr(nodeHex(id)) : fsNull()) + "}}";
  if (!firestorePatch(linkPath(), b)) Serial.printf("[Link] ✗ refused write failed (HTTP %d)\n", g_lastHttp);
}

// Loop: when a window has ended, write the result (retried each pass while offline).
void uploadLinkTest() {
  LOCK(); bool ready = g_link.resultReady; LinkTest lt = g_link; UNLOCK();
  if (!ready) return;
  unsigned long iv = linkInterval(lt.minGapMs);
  int expected = linkExpected(LINK_TEST_MS, iv);
  bool h = lt.heard > 0;
  String b = "{\"fields\":{"
    "\"state\":"           + fsStr("done") + ","
    "\"startedAt\":"       + fsTimeOrNull(lt.startEpoch) + ","
    "\"endedAt\":"         + fsTimeOrNull(lt.endEpoch) + ","
    "\"nodeId\":"          + fsStr(nodeHex(lt.nodeId)) + ","
    "\"windowSeconds\":"   + fsInt(LINK_TEST_MS / 1000) + ","
    "\"reportIntervalSec\":" + fsInt(iv / 1000) + ","
    "\"packetsHeard\":"    + fsInt(lt.heard) + ","
    "\"packetsExpected\":" + fsInt(expected) + ","
    "\"rssiAvg\":"         + (h ? fsInt(lroundf((float)lt.rssiSum / lt.heard)) : fsNull()) + ","
    "\"rssiMin\":"         + (h ? fsInt(lt.rssiMin) : fsNull()) + ","
    "\"rssiMax\":"         + (h ? fsInt(lt.rssiMax) : fsNull()) + ","
    "\"snrAvg\":"          + (h ? fsDbl(lt.snrSum / lt.heard) : fsNull()) + ","
    "\"snrMin\":"          + (h ? fsDbl(lt.snrMin) : fsNull()) + ","
    "\"noiseFloorDbm\":"   + (lt.noiseN >= LINK_NOISE_MIN_SAMPLES ? fsInt(medianInt(lt.noise, lt.noiseN)) : fsNull()) + ","
    "\"noiseSamples\":"    + fsInt(lt.noiseN) + ","
    "\"badFrames\":"       + fsInt(lt.bad) + ","
    "\"freqErrKhz\":"      + (lt.ferrN ? fsDbl(lt.ferrSum / lt.ferrN) : fsNull()) + "}}";
  if (firestorePatch(linkPath(), b)) {
    LOCK(); if (g_link.endMs == lt.endMs) g_link.resultReady = false; UNLOCK();
    Serial.printf("[Link] ✓ Result written: %d/%d packets\n", lt.heard, expected);
  }
}

void uploadDiscovery() {
  for (int k = 0; k < MAX_DISCOVERED; k++) {
    LOCK();
    if (k >= g_discN || !g_disc[k].dirty) { UNLOCK(); continue; }
    Discovered n = g_disc[k];
    g_disc[k].dirty = false;
    UNLOCK();
    String b = "{\"fields\":{\"nodeId\":" + fsStr(nodeHex(n.id)) + ",\"rssi\":" + fsInt(n.rssi) +
               ",\"fwVersion\":" + fsInt(n.fw) + ",\"seenAt\":{\"timestampValue\":\"" + nowISO() + "\"}}}";
    if (!firestorePatch(devPath() + "/discovery/" + nodeHex(n.id), b))
      Serial.printf("[LoRa] ✗ discovery write failed (HTTP %d)\n", g_lastHttp);
  }
}

// ── Scheduler (called from loop) ────────────────────────────────────
void setHubOnline(bool on) {
  LOCK(); bool was = gs.hubOnline; gs.hubOnline = on; UNLOCK();
  if (was == on) return;
  Serial.printf("[Hub ] %s\n", on ? "ONLINE" : "OFFLINE (control keeps running)");
  if (on) mirrorDevice(true);
}

void cloudBegin() {
  g_lastOk = millis();
  if (WiFi.status() != WL_CONNECTED || !timeSynced()) return;
  if (fbAuth()) registerDevice();
}

void cloudTick() {
  static unsigned long tStatus = 0, tCmd = 0, tCfg = 0, tReg = 0, tAuth = 0, tWifi = 0, tRecover = 0;
  static bool cfgOnce = false;
  unsigned long now = millis();

  if (WiFi.status() != WL_CONNECTED) {
    setHubOnline(false);
    g_ledMode = LED_CONNECTING;
    if (now - tWifi > 30000UL) { tWifi = now; WiFi.reconnect(); }
    g_lastOk = now;                               // recovery timer starts when Wi-Fi is back
    return;
  }
  g_ledMode = LED_ONLINE;
  if (!timeSynced()) return;                      // every write needs a real UTC time

  if (g_token.isEmpty() || now - g_tokenAt > TOKEN_REFRESH_MS) {
    if (g_token.isEmpty() ? (now - tAuth > 15000UL || tAuth == 0) : true) { tAuth = now; fbAuth(); }
    if (g_token.isEmpty()) { setHubOnline(false); return; }
  }
  if (!g_registered && (now - tReg > 30000UL || tReg == 0)) { tReg = now; registerDevice(); }

  LOCK(); bool dirty = gs.statusDirty; UNLOCK();
  if (now - tStatus >= STATUS_INTERVAL_MS || (dirty && now - tStatus >= STATUS_MIN_GAP_MS)) {
    tStatus = now;
    if (pushStatus()) { g_lastOk = millis(); setHubOnline(true); }
  }

  // no successful write for 30 s → reconnect Wi-Fi + new token
  if (millis() - g_lastOk > WRITE_FAIL_RECOVER_MS && now - tRecover > WRITE_FAIL_RECOVER_MS) {
    tRecover = now;
    Serial.println(F("[Hub ] Writes failing 30 s → reconnect Wi-Fi + refresh token"));
    setHubOnline(false);
    g_token = "";
    WiFi.disconnect();
    WiFi.reconnect();
    return;
  }

  if (now - tCfg >= CONFIG_POLL_MS || !cfgOnce) { tCfg = now; cfgOnce = true; pollConfig(); checkAlertsInApp(); }
  if (now - tCmd >= COMMAND_POLL_MS)            { tCmd = now; pollCommands(); }
  uploadDiscovery();
  uploadLinkTest();
  drainEvents();
}
