// Publish a hub firmware release for OTA (super admin only, runs on your PC).
//
//   node publish_firmware.js <hub_firmware.ino.bin> <version> [--notes "text"] [--url <https url>] [--dry-run]
//
// 1. Checks the file is an ESP32 app image and that <version> matches the
//    FW_VERSION string inside it (so the hub will not loop on a wrong version).
// 2. Uploads it to Firebase Storage (firmware/hub/aquadrops-hub-<version>.bin)
//    unless --url is given (file already hosted on any HTTPS link).
// 3. Writes firmware/latest {version, url, sha256, size, notes, publishedAt}
//    and an archive copy firmware/v<version>.
// Owners then see "Update available" in the app; the hub downloads the image,
// checks size + SHA-256, and rolls back by itself if the new firmware fails.
//
// Build the .bin with Partition Scheme "Minimal SPIFFS (1.9MB APP with OTA)":
//   Arduino IDE → Sketch → Export Compiled Binary → hub_firmware.ino.bin
//   (NOT the .merged.bin / .bootloader.bin / .partitions.bin)
//
// Needs scripts/serviceAccountKey.json (git-ignored).

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const BUCKET = 'water-level-moinitoring.firebasestorage.app';
const MAX_APP = 1966080;   // Minimal SPIFFS app slot (bytes)

function arg(name) {
  const i = process.argv.indexOf(name);
  return i > 0 ? process.argv[i + 1] : undefined;
}

async function main() {
  const [file, version] = process.argv.slice(2);
  const notes  = arg('--notes') || '';
  const url    = arg('--url');
  const dryRun = process.argv.includes('--dry-run');
  if (!file || !version || file.startsWith('--')) {
    console.log('usage: node publish_firmware.js <hub_firmware.ino.bin> <version> [--notes "text"] [--url <https url>] [--dry-run]');
    process.exit(1);
  }
  if (!/^\d+\.\d+\.\d+$/.test(version)) throw new Error(`version must look like 2.2.0 (got "${version}")`);
  if (url && !url.startsWith('https://')) throw new Error('--url must be https://');

  const bin = fs.readFileSync(file);
  if (bin[0] !== 0xE9) throw new Error('not an ESP32 app image (first byte is not 0xE9) — use hub_firmware.ino.bin, not the merged/bootloader file');
  if (bin.length > MAX_APP) throw new Error(`image ${bin.length} B is bigger than the OTA slot ${MAX_APP} B`);
  if (!bin.includes(Buffer.from(version + '\0'))) {
    throw new Error(`the image does not contain FW_VERSION "${version}". Set #define FW_VERSION "${version}" in hub_config.h and rebuild.`);
  }
  const sha256 = crypto.createHash('sha256').update(bin).digest('hex');
  const size = bin.length;
  console.log(`[fw] ${path.basename(file)}  ${size} bytes  sha256 ${sha256}`);

  if (dryRun) {
    console.log('[fw] --dry-run: nothing uploaded or written. Would write firmware/latest =',
      { version, url: url || `(Storage) firmware/hub/aquadrops-hub-${version}.bin`, sha256, size, notes });
    return;
  }

  const { initializeApp, cert } = require('firebase-admin/app');
  const { getFirestore, FieldValue } = require('firebase-admin/firestore');
  initializeApp({ credential: cert(require('./serviceAccountKey.json')), storageBucket: BUCKET });
  const db = getFirestore();

  let downloadUrl = url;
  if (!downloadUrl) {
    const { getStorage } = require('firebase-admin/storage');
    const dest = `firmware/hub/aquadrops-hub-${version}.bin`;
    const token = crypto.randomUUID();
    try {
      await getStorage().bucket().file(dest).save(bin, {
        contentType: 'application/octet-stream',
        metadata: { metadata: { firebaseStorageDownloadTokens: token } },
        resumable: false,
      });
    } catch (e) {
      throw new Error(`Storage upload failed (${e.message}). Is Firebase Storage enabled for the project? ` +
        'Otherwise host the .bin elsewhere and pass --url https://...');
    }
    downloadUrl = `https://firebasestorage.googleapis.com/v0/b/${BUCKET}/o/${encodeURIComponent(dest)}?alt=media&token=${token}`;
    console.log(`[fw] uploaded → ${dest}`);
  }

  const doc = { version, url: downloadUrl, sha256, size, notes, publishedAt: FieldValue.serverTimestamp() };
  await db.collection('firmware').doc(`v${version}`).set(doc);
  await db.collection('firmware').doc('latest').set(doc);
  console.log(`[fw] ✓ firmware/latest = v${version}. Owners will see "Update available".`);
}

main().catch((e) => { console.error('[fw] ✗', e.message); process.exit(1); });
