/**
 * seed_test_data.js
 * -----------------
 * Seeds Firestore with one test owner + one test device (hub_firmware v2.0 field names)
 * so you can run `flutter run -d chrome` and see the full dashboard immediately.
 *
 * Usage:
 *   1. Download a service account key from Firebase Console
 *      → Project Settings → Service accounts → Generate new private key
 *      → Save as scripts/serviceAccountKey.json
 *   2. cd scripts && node seed_test_data.js
 *
 * What it creates:
 *   users/{OWNER_UID}                        — owner user record (role: 'owner')
 *   devices/{DEVICE_ID}                      — device root doc
 *   devices/{DEVICE_ID}/status/current       — live hub status (v2.0 fields)
 *   devices/{DEVICE_ID}/config/settings      — device config
 *   devices/{DEVICE_ID}/alerts/{ALERT_ID}    — one sample active alert
 *   devices/{DEVICE_ID}/history/{DOC_ID} ×6  — last 24h history entries
 */

const { initializeApp, cert } = require('firebase-admin/app');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const path = require('path');

// ── Config ────────────────────────────────────────────────────────────────────
const SERVICE_ACCOUNT_PATH = path.join(__dirname, 'serviceAccountKey.json');

// IMPORTANT: replace these with the real UID of sk@gmail.com from Firebase Auth
// (Firebase Console → Authentication → Users → find sk@gmail.com → copy UID)
const OWNER_UID    = 'Iz6UqLbRJyNozRf1uwIKznOk0xJ2';   // sk@gmail.com UID
const OWNER_EMAIL  = 'sk@gmail.com';
const OWNER_NAME   = 'Suresh Kumar';

// Device MAC address (this becomes the device document ID, same as hubMacAddress)
const DEVICE_ID    = 'AABBCCDD1122';          // ← fake MAC for testing

// ── Init ──────────────────────────────────────────────────────────────────────
let serviceAccount;
try {
  serviceAccount = require(SERVICE_ACCOUNT_PATH);
} catch (e) {
  console.error('\n❌  serviceAccountKey.json not found at:', SERVICE_ACCOUNT_PATH);
  console.error('   Download it from Firebase Console → Project Settings → Service accounts\n');
  process.exit(1);
}

initializeApp({ credential: cert(serviceAccount) });

const db = getFirestore();

// ── Helpers ───────────────────────────────────────────────────────────────────
function minutesAgo(n) {
  return Timestamp.fromDate(new Date(Date.now() - n * 60 * 1000));
}
function hoursAgo(n) {
  return minutesAgo(n * 60);
}

// ── Seed ──────────────────────────────────────────────────────────────────────
async function seed() {
  console.log('\n🌱  Seeding Firestore test data for Aqua Drops dashboard...\n');

  // ── 1. Owner user doc ──────────────────────────────────────────────────────
  if (OWNER_UID === 'REPLACE_WITH_SK_UID') {
    console.warn('⚠️   OWNER_UID is not set — skipping user doc.');
    console.warn('    Set OWNER_UID in this script to the UID of sk@gmail.com\n');
  } else {
    await db.collection('users').doc(OWNER_UID).set({
      uid:         OWNER_UID,
      email:       OWNER_EMAIL,
      displayName: OWNER_NAME,
      role:        'owner',
      createdAt:   Timestamp.now(),
      updatedAt:   Timestamp.now(),
    }, { merge: true });
    console.log(`✅  users/${OWNER_UID}  (role: owner)`);
  }

  // ── 2. Device root doc ─────────────────────────────────────────────────────
  const ownerId = OWNER_UID === 'REPLACE_WITH_SK_UID'
    ? '*** fill OWNER_UID above ***'
    : OWNER_UID;

  await db.collection('devices').doc(DEVICE_ID).set({
    ownerId:       ownerId,
    deviceName:    'Terrace Tank – Block A',
    location:      'Rooftop, Block A',
    hardwareId:    DEVICE_ID,       // hub MAC address
    status:        'active',
    configVersion: 1,
    // Pairing info (written by hub after PKT_PAIR_ACK)
    paired:        true,
    pairedNodeId:  'A1B2C3D4',      // 8-hex node ID
    pairedNodeAddr: 10,             // LoRa 1-byte address
    hubOnline:     true,            // used by onlineDevicesProvider query
    createdAt:     Timestamp.now(),
    updatedAt:     Timestamp.now(),
  }, { merge: true });
  console.log(`✅  devices/${DEVICE_ID}`);

  // ── 3. status/current — hub firmware v2.0 field names ─────────────────────
  // These are EXACTLY what hub_firmware.ino pushStatus() writes.
  await db
    .collection('devices').doc(DEVICE_ID)
    .collection('status').doc('current')
    .set({
      // Level
      waterLevelPercent:    68,          // int 0-100
      levelValidity:        'valid',     // 'valid' | 'fault' | 'stale' | 'unknown'

      // Motor
      motorState:           'idle',      // 'idle'|'requested'|'running'|'stopping'|'cooldown'|'fault'
      motorMode:            'auto',      // 'auto' | 'manual'
      motorConfirmedRunning: false,      // CT-confirmed true running
      motorCurrentAmps:     0.0,        // double
      motorRunningSince:    null,        // Timestamp | null

      // Hub connectivity — BOOL (not string!)
      hubOnline:            true,        // ← firmware writes bool, app derives string
      wifiRssi:             -52,         // WiFi signal dBm
      nodeRssi:             -74,         // LoRa signal from node dBm (shown as 'rssi' in model)

      // Inlet sensor
      inletFlowDetected:    false,       // from PKT_DATA sensorFlags bit 3

      // Misc
      activeAlertCount:     1,
      lastSeenAt:           minutesAgo(2),   // hub last pushed ~2 min ago
    }, { merge: true });
  console.log(`✅  devices/${DEVICE_ID}/status/current`);

  // ── 4. config/settings ────────────────────────────────────────────────────
  await db
    .collection('devices').doc(DEVICE_ID)
    .collection('config').doc('settings')
    .set({
      operatingMode:          'auto',
      minLevelPercent:        25,         // motor-on threshold
      maxLevelPercent:        100,        // motor-off threshold
      motorEnabled:           true,
      cooldownMinutes:        10,
      configVersion:          1,
      tankCapacityLitres:     1000,
      levelPercentages:       [25, 50, 75, 100],
      levelCount:             4,
      sourceType:             'borewell',
      sourceName:             '',
      ugTankEnabled:          false,
      ugTankCapacityLitres:   2000,
      alertLowLevelPct:       15,
      alertMotorOverloadAmps: 10.0,
      alertOfflineMinutes:    15,
      updatedAt:              Timestamp.now(),
    }, { merge: true });
  console.log(`✅  devices/${DEVICE_ID}/config/settings`);

  // ── 5. Sample active alert ─────────────────────────────────────────────────
  await db
    .collection('devices').doc(DEVICE_ID)
    .collection('alerts').doc('alert_001')
    .set({
      alertType:   'critical_low_water',
      status:      'active',
      message:     'Water level dropped below 15% — check supply.',
      level:       12,
      createdAt:   minutesAgo(45),
      updatedAt:   minutesAgo(45),
    }, { merge: true });
  console.log(`✅  devices/${DEVICE_ID}/alerts/alert_001`);

  // ── 6. History entries (last 6h every hour) ───────────────────────────────
  const historyEntries = [
    // [hoursAgo, levelPct, motorState]
    [6, 18, 'running'],
    [5, 32, 'running'],
    [4, 48, 'running'],
    [3, 62, 'idle'],
    [2, 65, 'idle'],
    [1, 68, 'idle'],
  ];
  for (const [hAgo, level, mState] of historyEntries) {
    const docId = `h_${Date.now()}_${hAgo}`;
    await db
      .collection('devices').doc(DEVICE_ID)
      .collection('history').doc(docId)
      .set({
        timestamp:          hoursAgo(hAgo),
        waterLevelPercent:  level,
        levelValidity:      'valid',
        motorState:         mState,
        motorConfirmedRunning: mState === 'running',
        inletFlowDetected:  mState === 'running',
        motorCurrentAmps:   mState === 'running' ? 4.2 : 0.0,
        nodeRssi:           -72,
        hubOnline:          true,
      });
  }
  console.log(`✅  devices/${DEVICE_ID}/history  (6 entries)`);

  // ── Summary ───────────────────────────────────────────────────────────────
  console.log('\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
  console.log('✅  Seed complete!\n');
  console.log('What to do next:');
  console.log('  1. cd ..  (back to repo root)');
  console.log('  2. flutter pub get');
  console.log('  3. flutter run -d chrome');
  console.log('  4. Login as shubham@aquadrops.com  → Super Admin dashboard');
  console.log(`  5. Login as ${OWNER_EMAIL}         → Owner dashboard`);
  if (OWNER_UID === 'REPLACE_WITH_SK_UID') {
    console.log('\n⚠️   Owner dashboard will show "No device" until you set OWNER_UID');
    console.log('   Firebase Console → Authentication → Users → find sk@gmail.com → copy UID');
    console.log('   Paste it into OWNER_UID in this script and re-run.\n');
  }
  console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n');
}

seed().catch(e => { console.error('❌  Seed failed:', e.message); process.exit(1); });
