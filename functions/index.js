// Aqua Drops Cloud Functions (region asia-south1 = the Firestore database).
//   onAlertCreated        devices/{deviceId}/alerts/{alertId} created → FCM push to the owner(s)
//   sendTestNotification  callable, signed in → "Test notification" to the caller's own phone
// Needs the Blaze plan. Deploy: firebase deploy --only functions
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const logger = require('firebase-functions/logger');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const push = require('./push');

initializeApp();
const REGION = 'asia-south1';

// Remove users/{uid}.fcmToken, but only if it is still the token FCM rejected
// (the phone may have saved a new one meanwhile).
async function dropToken(db, uid, token) {
  const ref = db.collection('users').doc(uid);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (snap.exists && snap.get('fcmToken') === token) {
      tx.update(ref, { fcmToken: FieldValue.delete(), fcmTokenRemovedAt: FieldValue.serverTimestamp() });
    }
  });
  logger.info(`Removed unregistered FCM token of user ${uid}`);
}

async function sendAlertPush({ db, messaging, deviceId, alertId, alert, nowMs }) {
  const skip = push.skipReason(alert, nowMs);
  if (skip) { logger.info(`No push for ${deviceId}/${alertId}: ${skip}`); return { sent: 0, skipped: skip }; }

  const devSnap = await db.collection('devices').doc(deviceId).get();
  if (!devSnap.exists) return { sent: 0, skipped: 'device not found' };
  const device = devSnap.data();
  const owners = push.ownersOf(device);
  if (!owners.length) return { sent: 0, skipped: 'no owner' };

  const users = await Promise.all(owners.map((uid) => db.collection('users').doc(uid).get()));
  const targets = [];
  for (const u of users) {
    if (u.exists && push.userWants(u.data(), alert.alertType)) targets.push({ uid: u.id, token: u.get('fcmToken') });
  }
  if (!targets.length) return { sent: 0, skipped: 'no owner wants this alert' };

  const messages = targets.map((t) => push.buildMessage({
    token: t.token, alert, deviceId, alertId, deviceName: device.deviceName,
  }));
  const res = await messaging.sendEach(messages);
  let sent = 0;
  await Promise.all(res.responses.map(async (r, i) => {
    if (r.success) { sent++; return; }
    logger.warn(`Push to user ${targets[i].uid} failed: ${r.error && r.error.code}`);
    if (push.isDeadToken(r.error)) await dropToken(db, targets[i].uid, targets[i].token);
  }));
  return { sent };
}

exports.onAlertCreated = onDocumentCreated(
  { document: 'devices/{deviceId}/alerts/{alertId}', region: REGION },
  async (event) => {
    if (!event.data) return;
    const r = await sendAlertPush({
      db: getFirestore(), messaging: getMessaging(),
      deviceId: event.params.deviceId, alertId: event.params.alertId,
      alert: event.data.data(), nowMs: Date.now(),
    });
    logger.info(`Alert ${event.params.deviceId}/${event.params.alertId}: ${JSON.stringify(r)}`);
  });

exports.sendTestNotification = onCall({ region: REGION }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in first.');
  const db = getFirestore();
  const uid = request.auth.uid;
  const snap = await db.collection('users').doc(uid).get();
  const token = snap.exists ? snap.get('fcmToken') : null;
  if (typeof token !== 'string' || !token) {
    throw new HttpsError('failed-precondition', 'This phone is not registered for notifications yet.');
  }
  try {
    await getMessaging().send({
      token,
      notification: { title: 'Test notification', body: 'Aqua Drops alerts will appear like this.' },
      data: { type: 'test' },
      android: { priority: 'high', notification: { channelId: 'alerts' } },
    });
  } catch (e) {
    if (push.isDeadToken(e)) {
      await dropToken(db, uid, token);
      throw new HttpsError('failed-precondition', 'This phone is no longer registered. Open the app again to re-register.');
    }
    logger.error('Test push failed', e);
    throw new HttpsError('internal', 'Could not send the test notification.');
  }
  return { sent: true };
});

exports._sendAlertPush = sendAlertPush;   // for tests
