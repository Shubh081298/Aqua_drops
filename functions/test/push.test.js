const test = require('node:test');
const assert = require('node:assert');
const push = require('../push');
const { _sendAlertPush } = require('../index');

const NOW = Date.parse('2026-12-20T10:00:00Z');
const alert = (o = {}) => ({ alertType: 'single_phase', status: 'active', message: 'phase loss on L2',
  createdAt: new Date(NOW - 60000), ...o });

test('event alerts are not pushed', () => {
  assert.ok(push.skipReason(alert({ alertType: 'motor_auto_start' }), NOW));
  assert.ok(push.skipReason(alert({ alertType: 'tank_full' }), NOW));
  assert.strictEqual(push.skipReason(alert(), NOW), null);
  assert.strictEqual(push.skipReason(alert({ alertType: 'critical_low_water' }), NOW), null);
});

test('late uploads (hub was offline > 2 h) are not pushed', () => {
  assert.ok(push.skipReason(alert({ createdAt: new Date(NOW - 3 * 3600e3) }), NOW));
  assert.strictEqual(push.skipReason(alert({ createdAt: '2026-12-20T09:30:00Z' }), NOW), null);
});

test('user switches: default on, per type off, master off', () => {
  const u = { fcmToken: 'T' };
  assert.ok(push.userWants(u, 'single_phase'));
  assert.ok(!push.userWants({ ...u, notifyEnabled: false }, 'single_phase'));
  assert.ok(!push.userWants({ ...u, notifyTypes: { single_phase: false } }, 'single_phase'));
  assert.ok(push.userWants({ ...u, notifyTypes: { motor_fault: false } }, 'single_phase'));
  assert.ok(!push.userWants({}, 'single_phase'), 'no token');
  assert.ok(!push.userWants({ ...u, status: 'inactive' }, 'single_phase'), 'suspended owner');
});

test('message: title, body, data, alerts channel', () => {
  const m = push.buildMessage({ token: 'T', alert: alert(), deviceId: 'E0:8C', alertId: 'a1', deviceName: 'Home' });
  assert.strictEqual(m.notification.title, 'Home: Single-phasing — motor stopped');
  assert.strictEqual(m.notification.body, 'phase loss on L2');
  assert.deepStrictEqual(m.data, { type: 'alert', deviceId: 'E0:8C', alertId: 'a1', alertType: 'single_phase' });
  assert.strictEqual(m.android.notification.channelId, 'alerts');
  assert.strictEqual(m.android.priority, 'high');
});

// ── fake Firestore + FCM for sendAlertPush ──
function fakeDb(docs) {
  const snap = (path) => ({
    exists: path in docs, id: path.split('/').pop(),
    data: () => docs[path], get: (k) => (docs[path] || {})[k],
  });
  const ref = (path) => ({ path, get: async () => snap(path) });
  return {
    docs,
    collection: (c) => ({ doc: (id) => ref(`${c}/${id}`) }),
    runTransaction: async (fn) => fn({
      get: async (r) => snap(r.path),
      update: (r, v) => { for (const k of Object.keys(v)) { if (k === 'fcmToken') delete docs[r.path].fcmToken; } },
    }),
  };
}
function fakeFcm(failTokens = {}) {
  const sent = [];
  return { sent, sendEach: async (msgs) => ({ responses: msgs.map((m) => {
    sent.push(m);
    return failTokens[m.token] ? { success: false, error: { code: failTokens[m.token] } } : { success: true };
  }) }) };
}

test('push goes to the owner only, and a dead token is removed', async () => {
  const db = fakeDb({
    'devices/D1': { ownerId: 'U1', deviceName: 'Home' },
    'users/U1': { fcmToken: 'DEAD', status: 'active' },
    'users/U2': { fcmToken: 'OTHER' },
  });
  const fcm = fakeFcm({ DEAD: 'messaging/registration-token-not-registered' });
  const r = await _sendAlertPush({ db, messaging: fcm, deviceId: 'D1', alertId: 'a1', alert: alert(), nowMs: NOW });
  assert.strictEqual(fcm.sent.length, 1);
  assert.strictEqual(fcm.sent[0].token, 'DEAD');
  assert.strictEqual(r.sent, 0);
  assert.strictEqual(db.docs['users/U1'].fcmToken, undefined, 'unregistered token removed');
  assert.strictEqual(db.docs['users/U2'].fcmToken, 'OTHER', 'other users untouched');
});

test('a transient FCM error keeps the token', async () => {
  const db = fakeDb({ 'devices/D1': { ownerId: 'U1' }, 'users/U1': { fcmToken: 'T' } });
  const fcm = fakeFcm({ T: 'messaging/internal-error' });
  await _sendAlertPush({ db, messaging: fcm, deviceId: 'D1', alertId: 'a1', alert: alert(), nowMs: NOW });
  assert.strictEqual(db.docs['users/U1'].fcmToken, 'T');
});

test('no push when the owner turned the type off or the device has no owner', async () => {
  const fcm = fakeFcm();
  let db = fakeDb({ 'devices/D1': { ownerId: 'U1' }, 'users/U1': { fcmToken: 'T', notifyTypes: { single_phase: false } } });
  let r = await _sendAlertPush({ db, messaging: fcm, deviceId: 'D1', alertId: 'a1', alert: alert(), nowMs: NOW });
  assert.strictEqual(fcm.sent.length, 0); assert.ok(r.skipped);
  db = fakeDb({ 'devices/D1': { ownerId: '' } });
  r = await _sendAlertPush({ db, messaging: fcm, deviceId: 'D1', alertId: 'a1', alert: alert(), nowMs: NOW });
  assert.strictEqual(fcm.sent.length, 0); assert.strictEqual(r.skipped, 'no owner');
});
