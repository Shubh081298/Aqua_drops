// ═══════════════════════════════════════════════════════════════════
//  OTA FIRMWARE UPDATE with automatic rollback. Runs in the Arduino loop.
//
//  1. Super admin publishes firmware/latest {version, url, sha256, size, notes}
//     (scripts/publish_firmware.js).
//  2. Owner taps Update in the app → command "ota_update".
//  3. Hub refuses while the motor runs. Otherwise it reads firmware/latest
//     ITSELF (never a URL from the command), downloads into the OTHER app
//     partition and checks size + SHA-256. Only a complete, matching image is
//     made bootable; anything else is thrown away and the running firmware
//     stays. Power loss during download = nothing changes.
//  4. Reboot into the new image in "pending verify" state. It must pass a
//     self-test within OTA_VERIFY_MS: control task alive + a successful status
//     write to Firestore. Then it marks itself valid.
//  5. Crash, watchdog reset, hang or failed self-test before that → the
//     bootloader boots the previous firmware again (rollback), which then
//     reports otaState "rolled_back".
//
//  Needs a partition table with two app slots. Arduino IDE:
//  Tools → Partition Scheme → "Minimal SPIFFS (1.9MB APP with OTA)".
//
//  Status fields (status/current): otaState, otaProgress, otaTargetVersion,
//  otaMessage, firmwareVersion.
//  otaState: "" | downloading | installing | rebooting | verifying |
//            success | failed | rolled_back
// ═══════════════════════════════════════════════════════════════════
#include <Update.h>
#include <esp_ota_ops.h>
#include <mbedtls/sha256.h>

static bool          g_otaPendingVerify = false;
static unsigned long g_otaVerifyStart   = 0;
static uint8_t       g_otaBuf[4096];

// verifyRollbackLater() → true lives in ota_rollback.cpp (needs C linkage).

static void otaSetState(const char* st, int progress, const String& target, const String& msg, bool persist) {
  LOCK();
  strlcpy(gs.otaState,  st,             sizeof(gs.otaState));
  strlcpy(gs.otaTarget, target.c_str(), sizeof(gs.otaTarget));
  strlcpy(gs.otaMsg,    msg.c_str(),    sizeof(gs.otaMsg));
  gs.otaProgress = progress;
  gs.statusDirty = true;
  UNLOCK();
  if (persist) {
    Preferences p; p.begin(NVS_NAMESPACE, false);
    p.putString("ota_st", st); p.putString("ota_tgt", target); p.putString("ota_msg", msg);
    p.end();
  }
  Serial.printf("[OTA ] %s %s%s%s\n", st, target.c_str(), msg.isEmpty() ? "" : " — ", msg.c_str());
}

// "2.10.1" > "2.9.3"
int otaCompareVersions(const String& a, const String& b) {
  int ai = 0, bi = 0;
  for (int k = 0; k < 4; k++) {
    long x = 0, y = 0;
    while (ai < (int)a.length() && isdigit(a[ai])) x = x * 10 + (a[ai++] - '0');
    while (bi < (int)b.length() && isdigit(b[bi])) y = y * 10 + (b[bi++] - '0');
    if (x != y) return x < y ? -1 : 1;
    if (ai < (int)a.length()) ai++;
    if (bi < (int)b.length()) bi++;
  }
  return 0;
}

// setup(), before Wi-Fi: find out if we are a fresh image on trial, or the old
// image after a rollback, and restore the last OTA result for the app.
void otaBootCheck() {
  const esp_partition_t* run  = esp_ota_get_running_partition();
  const esp_partition_t* next = esp_ota_get_next_update_partition(nullptr);
  esp_ota_img_states_t st;
  bool pending = run && esp_ota_get_state_partition(run, &st) == ESP_OK && st == ESP_OTA_IMG_PENDING_VERIFY;

  Preferences p; p.begin(NVS_NAMESPACE, true);
  String lastSt  = p.getString("ota_st", "");
  String lastTgt = p.getString("ota_tgt", "");
  String lastMsg = p.getString("ota_msg", "");
  String why     = p.getString("ota_why", "");
  p.end();

  Serial.printf("[OTA ] Running %s (%u KB), OTA slot %s (%u KB)\n",
                run ? run->label : "?", run ? (unsigned)(run->size / 1024) : 0,
                next ? next->label : "NONE", next ? (unsigned)(next->size / 1024) : 0);
  if (!next) Serial.println(F("[OTA ] ⚠ No OTA partition — select Partition Scheme \"Minimal SPIFFS (1.9MB APP with OTA)\" and flash by USB"));

  if (pending) {
    g_otaPendingVerify = true;
    g_otaVerifyStart   = millis();
    otaSetState("verifying", 100, FW_VERSION, "self-test after update", true);
    return;
  }
  if (lastSt == "rebooting" && lastTgt != FW_VERSION) {
    // We set the new image bootable and rebooted, yet the old version is running → rolled back.
    otaSetState("rolled_back", 0, lastTgt,
                String("v") + lastTgt + " failed" + (why.isEmpty() ? String("") : String(": ") + why) + " — back on v" FW_VERSION, true);
    Preferences q; q.begin(NVS_NAMESPACE, false); q.remove("ota_why"); q.end();
    return;
  }
  if (lastSt == "verifying" && lastTgt == FW_VERSION) {     // valid already, NVS not updated (power cut)
    otaSetState("success", 100, lastTgt, "updated to v" FW_VERSION, true);
    return;
  }
  if (lastSt.length()) otaSetState(lastSt.c_str(), lastSt == "success" ? 100 : 0, lastTgt, lastMsg, false);
}

// loop(): finish the self-test of a fresh image.
void otaVerifyTick() {
  if (!g_otaPendingVerify) return;
  static uint32_t lastBeat = 0;
  static unsigned long beatAt = 0;
  unsigned long now = millis();
  if (g_ctlBeat != lastBeat) { lastBeat = g_ctlBeat; beatAt = now; }
  bool controlAlive = now - beatAt < 2000UL;
  LOCK(); bool online = gs.hubOnline; UNLOCK();

  if (online && controlAlive && now - g_otaVerifyStart >= OTA_VERIFY_MIN_MS) {
    if (esp_ota_mark_app_valid_cancel_rollback() == ESP_OK) {
      g_otaPendingVerify = false;
      otaSetState("success", 100, FW_VERSION, "updated to v" FW_VERSION, true);
    }
    return;
  }
  if (now - g_otaVerifyStart > OTA_VERIFY_MS) {
    String why = !online ? String("no cloud connection after update") : String("control task not running");
    Serial.printf("[OTA ] ✗ Self-test failed (%s) → rollback\n", why.c_str());
    Preferences p; p.begin(NVS_NAMESPACE, false);
    p.putString("ota_st", "rebooting"); p.putString("ota_why", why);   // old image reports rolled_back
    p.end();
    LOCK(); stopMotor("ota_rollback"); UNLOCK();
    delay(300);
    esp_ota_mark_app_invalid_rollback_and_reboot();
  }
}

static String otaFail(const String& tgt, const String& msg) {
  otaSetState("failed", 0, tgt, msg, true);
  LOCK(); gs.otaBusy = false; UNLOCK();
  pushStatus();
  return msg;
}

// Command "ota_update". Returns "" once the download has STARTED (the command is
// marked succeeded right away); progress and result go to status/current.
// A refusal before the start is returned as the command's failure reason.
String runOtaUpdate(const String& cmdDocName) {
  if (g_otaPendingVerify) return "previous update is still being verified";
  const esp_partition_t* part = esp_ota_get_next_update_partition(nullptr);
  if (!part) return "this hub has no OTA partition (flash once by USB with Minimal SPIFFS)";

  LOCK();
  String busy;
  if (motorOn())                busy = "motor is running — stop it first";
  else if (gs.motor == M_STOPPING) busy = "motor is stopping — try again in a few seconds";
  else if (gs.otaBusy)          busy = "update already running";
  if (busy.isEmpty()) gs.otaBusy = true;          // blocks motor starts from now on
  UNLOCK();
  if (!busy.isEmpty()) return busy;

  // ── read the release the super admin published ──
  String resp;
  int code = firestoreGet(OTA_RELEASE_DOC, resp);
  JsonDocument d;
  if (code != 200 || deserializeJson(d, resp)) { LOCK(); gs.otaBusy = false; UNLOCK(); return "no firmware published (HTTP " + String(code) + ")"; }
  JsonVariantConst f = d["fields"];
  String ver = f["version"]["stringValue"] | "";
  String url = f["url"]["stringValue"] | "";
  String sha = f["sha256"]["stringValue"] | "";
  long   size = f["size"]["integerValue"].is<const char*>() ? atol(f["size"]["integerValue"].as<const char*>()) : 0;
  sha.toLowerCase();
  String bad;
  if (ver.isEmpty() || url.isEmpty())             bad = "release has no version / url";
  else if (sha.length() != 64)                    bad = "release has no valid sha256";
  else if (size <= 0)                             bad = "release has no size";
  else if ((uint32_t)size > part->size)           bad = String("image (") + (size / 1024) + " KB) bigger than OTA slot (" + (part->size / 1024) + " KB)";
  else if (otaCompareVersions(ver, FW_VERSION) <= 0) bad = String("already on v" FW_VERSION " (latest is v") + ver + ")";
  if (!bad.isEmpty()) { LOCK(); gs.otaBusy = false; UNLOCK(); return bad; }

  markCommandDone(cmdDocName, "succeeded", "update to v" + ver + " started");
  otaSetState("downloading", 0, ver, "", true);
  pushStatus();

  // ── download → other partition, hashing as we go ──
  WiFiClientSecure c; c.setInsecure();            // integrity comes from the SHA-256 check below
  HTTPClient h;
  h.setFollowRedirects(HTTPC_STRICT_FOLLOW_REDIRECTS);
  h.setTimeout(15000);
  if (!h.begin(c, url)) return otaFail(ver, "bad download url");
  int hc = h.GET();
  if (hc != 200) { h.end(); return otaFail(ver, "download HTTP " + String(hc)); }
  int len = h.getSize();
  if (len > 0 && len != size) { h.end(); return otaFail(ver, "server size " + String(len) + " ≠ " + String(size)); }
  if (!Update.begin(size, U_FLASH)) { h.end(); return otaFail(ver, String("cannot start: ") + Update.errorString()); }

  mbedtls_sha256_context sc;
  mbedtls_sha256_init(&sc);
  mbedtls_sha256_starts(&sc, 0);
  WiFiClient* s = h.getStreamPtr();
  long got = 0;
  unsigned long lastData = millis(), lastPush = 0;
  int lastPct = -1;
  while (got < size) {
    esp_task_wdt_reset();
    size_t avail = s->available();
    if (!avail) {
      if (!h.connected() && !s->available()) break;
      if (millis() - lastData > 20000UL) break;     // stalled 20 s
      delay(5);
      continue;
    }
    int n = s->readBytes(g_otaBuf, min((long)sizeof(g_otaBuf), min((long)avail, size - got)));
    if (n <= 0) continue;
    lastData = millis();
    mbedtls_sha256_update(&sc, g_otaBuf, n);
    if (Update.write(g_otaBuf, n) != (size_t)n) break;
    got += n;
    int pct = (int)(got * 100 / size);
    if (pct != lastPct && millis() - lastPush > 2000UL) {
      lastPct = pct; lastPush = millis();
      LOCK(); gs.otaProgress = pct; gs.statusDirty = true; UNLOCK();
      Serial.printf("[OTA ] %d%%\n", pct);
      pushStatus();
    }
  }
  h.end();
  uint8_t dig[32];
  mbedtls_sha256_finish(&sc, dig);
  mbedtls_sha256_free(&sc);

  if (got != size) { Update.abort(); return otaFail(ver, "download stopped at " + String(got * 100 / size) + "%"); }
  char hex[65];
  for (int i = 0; i < 32; i++) sprintf(hex + i * 2, "%02x", dig[i]);
  if (sha != hex) { Update.abort(); return otaFail(ver, "checksum mismatch — image rejected"); }

  otaSetState("installing", 100, ver, "", false);
  pushStatus();
  if (!Update.end(false) || !Update.isFinished()) return otaFail(ver, String("install failed: ") + Update.errorString());

  // Bootable. From here a failed self-test on the new image rolls back to this one.
  otaSetState("rebooting", 100, ver, "", true);
  pushStatus();
  restartHub("firmware update");
  return "";
}

void otaPrint() {
  const esp_partition_t* run  = esp_ota_get_running_partition();
  const esp_partition_t* next = esp_ota_get_next_update_partition(nullptr);
  LOCK(); HubState s = gs; UNLOCK();
  Serial.printf("  OTA     : fw %s  running %s  slot %s (%u KB)  state %s %d%% %s %s%s\n", FW_VERSION,
                run ? run->label : "?", next ? next->label : "NONE", next ? (unsigned)(next->size / 1024) : 0,
                s.otaState[0] ? s.otaState : "-", s.otaProgress, s.otaTarget, s.otaMsg,
                g_otaPendingVerify ? "  [SELF-TEST RUNNING]" : "");
}
