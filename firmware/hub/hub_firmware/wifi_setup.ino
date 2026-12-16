// ═══════════════════════════════════════════════════════════════════
//  WI-FI SETUP: hotspot + captive page, BOOT reset, device (claim) code
//
//  NVS (namespace "aquadrops"): ssid, pass, lasterr, claimcode
//  BOOT held 10 s clears ssid/pass only. The claim code and the MAC-based
//  device ID stay, so the owner stays linked and a printed code stays valid.
// ═══════════════════════════════════════════════════════════════════

WebServer setupServer(80);
DNSServer dnsServer;
String    g_scanOptions;
String    g_portalError;
unsigned long g_btnDownAt = 0;

bool loadWifiCreds() {
  Preferences p; p.begin(NVS_NAMESPACE, true);
  g_wifiSsid = p.getString("ssid", "");
  g_wifiPass = p.getString("pass", "");
  p.end();
  return !g_wifiSsid.isEmpty();
}

void saveWifiCreds(const String& ssid, const String& pass) {
  Preferences p; p.begin(NVS_NAMESPACE, false);
  p.putString("ssid", ssid); p.putString("pass", pass);
  p.end();
}

void clearWifiCreds() {
  Preferences p; p.begin(NVS_NAMESPACE, false);
  p.remove("ssid"); p.remove("pass"); p.remove("lasterr");
  p.end();
}

void setLastError(const String& msg) {
  Preferences p; p.begin(NVS_NAMESPACE, false);
  p.putString("lasterr", msg);
  p.end();
}

String takeLastError() {
  Preferences p; p.begin(NVS_NAMESPACE, false);
  String e = p.getString("lasterr", "");
  if (!e.isEmpty()) p.remove("lasterr");
  p.end();
  return e;
}

// Join the saved network; false after WIFI_CONNECT_MS.
bool connectSavedWifi() {
  Serial.printf("[WiFi] Connecting to \"%s\"", g_wifiSsid.c_str());
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(g_wifiSsid.c_str(), g_wifiPass.c_str());
  unsigned long start = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - start < WIFI_CONNECT_MS) {
    delay(250);
    if ((millis() - start) % 2000 < 250) Serial.print('.');
  }
  Serial.println();
  if (WiFi.status() == WL_CONNECTED) return true;
  Serial.println(F("[WiFi] ✗ Could not join within 30 s"));
  WiFi.disconnect(true);
  return false;
}

// Called from the control task every 10 ms. Hold BOOT 10 s → forget Wi-Fi.
void checkFactoryReset() {
  if (digitalRead(RESET_BTN_PIN) == LOW) {
    if (g_btnDownAt == 0) g_btnDownAt = millis();
    if (millis() - g_btnDownAt >= RESET_HOLD_MS && !g_restartRequested) {
      Serial.println(F("\n[Reset] BOOT held 10 s → forgetting Wi-Fi"));
      clearWifiCreds();
      buzz(BZ_CHIRP2);
      g_restartRequested = true;           // loop() restarts (writes hubOnline=false first)
      if (g_portalActive) { delay(600); digitalWrite(RELAY_PIN, RELAY_ACTIVE_HIGH ? LOW : HIGH); ESP.restart(); }
    }
  } else {
    g_btnDownAt = 0;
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

void scanNetworks() {
  Serial.print(F("[Setup] Scanning Wi-Fi..."));
  int n = WiFi.scanNetworks();
  g_scanOptions = "";
  for (int i = 0; i < n && i < 20; i++) {
    String ssid = WiFi.SSID(i);
    if (ssid.isEmpty()) continue;
    bool dup = false;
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

void handleSetupRoot() {
  String h = pageHeader();
  h += F("<div class=c>");
  if (!g_portalError.isEmpty())
    h += "<div class=err>" + htmlEscape(g_portalError) + "</div>";
  h += "<div class=code><small>Device code — write it down, you need it in the app"
       "</small><b>" + g_claimCode + "</b>"
       "<small style='margin-top:6px'>Device ID: " + g_deviceMac + "</small></div>";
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
  delay(1500);
  digitalWrite(RELAY_PIN, RELAY_ACTIVE_HIGH ? LOW : HIGH);
  ESP.restart();
}

void handleSetupRedirect() {
  setupServer.sendHeader("Location", "http://192.168.4.1/", true);
  setupServer.send(302, "text/plain", "");
}

// Hotspot + captive page. allowReturn=false: stays until Save (restart).
// allowReturn=true (Wi-Fi saved but join failed): returns after PORTAL_IDLE_MS
// with nobody connected, so the hub carries on offline and keeps retrying.
void runSetupPortal(const String& errorMsg, bool allowReturn) {
  g_portalError  = errorMsg;
  g_portalActive = true;
  g_ledMode      = LED_SETUP;

  WiFi.disconnect(true);
  WiFi.mode(WIFI_AP_STA);
  delay(100);
  String mac = g_deviceMac; mac.replace(":", "");
  String apSsid = String(AP_SSID_PREFIX) + mac.substring(8);
  Serial.printf("[Setup] Device code (for Add Hub): %s\n", g_claimCode.c_str());

  scanNetworks();

  IPAddress apIP(192, 168, 4, 1);
  WiFi.softAPConfig(apIP, apIP, IPAddress(255, 255, 255, 0));
  if (strlen(AP_PASSWORD) >= 8) WiFi.softAP(apSsid.c_str(), AP_PASSWORD);
  else                          WiFi.softAP(apSsid.c_str());

  dnsServer.start(53, "*", apIP);
  setupServer.on("/",     HTTP_GET,  handleSetupRoot);
  setupServer.on("/scan", HTTP_GET,  handleSetupScan);
  setupServer.on("/save", HTTP_POST, handleSetupSave);
  setupServer.onNotFound(handleSetupRedirect);
  setupServer.begin();

  Serial.printf("[Setup] Hotspot \"%s\" open → http://192.168.4.1\n", apSsid.c_str());
  if (!errorMsg.isEmpty()) Serial.printf("[Setup] Last error: %s\n", errorMsg.c_str());
  buzz(BZ_CHIRP2);

  unsigned long idleSince = millis();
  for (;;) {
    dnsServer.processNextRequest();
    setupServer.handleClient();
    if (Serial.available()) handleSerial();          // bench commands work in setup too
    if (WiFi.softAPgetStationNum() > 0) idleSince = millis();
    if (allowReturn && millis() - idleSince > PORTAL_IDLE_MS) {
      Serial.println(F("[Setup] Idle 5 min with saved Wi-Fi → leaving hotspot, retrying Wi-Fi"));
      break;
    }
    delay(2);
  }
  setupServer.stop();
  dnsServer.stop();
  WiFi.softAPdisconnect(true);
  g_portalActive = false;
  g_ledMode      = LED_CONNECTING;
}

// ── Device (claim) code ─────────────────────────────────────────────
// 6 characters, no look-alikes (no 0/O, 1/I/L). Kept in NVS for life.
static const char CLAIM_ALPHABET[] = "23456789ABCDEFGHJKMNPQRSTUVWXYZ";

void ensureClaimCode() {
  if (!g_claimCode.isEmpty()) return;
  Preferences p; p.begin(NVS_NAMESPACE, false);
  g_claimCode = p.getString("claimcode", "");
  if (g_claimCode.length() != 6) {
    g_claimCode = "";
    const size_t n = sizeof(CLAIM_ALPHABET) - 1;
    for (int i = 0; i < 6; i++) g_claimCode += CLAIM_ALPHABET[esp_random() % n];  // radio on → true RNG
    p.putString("claimcode", g_claimCode);
    Serial.println(F("[Hub ] New device code generated"));
  }
  p.end();
}

void forgetClaimCode() {
  Preferences p; p.begin(NVS_NAMESPACE, false);
  p.remove("claimcode");
  p.end();
  g_claimCode = "";
}
