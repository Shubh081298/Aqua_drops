// Pure logic for alert pushes: who gets a push, what it says, which tokens
// FCM rejected. No Firebase imports here, so test/push.test.js can run it.

// Alert types that are events, not problems: no push (motor start / stop, level change).
const NO_PUSH_TYPES = new Set(['motor_auto_start', 'tank_full']);

// An alert uploaded long after it happened (hub was offline) is not pushed.
const MAX_AGE_MS = 2 * 60 * 60 * 1000;

// Title per alertType (keys = the hub's ALERT_NAME values in hub_types.h).
const TITLES = {
  critical_low_water:      'Water level low',
  dry_run_detected:        'Dry run · motor stopped',
  node_offline:            'Tank sensor offline',
  motor_overload:          'Motor overload · motor stopped',
  motor_fault:             'Motor fault · motor stopped',
  ug_tank_empty:           'Underground tank empty',
  motor_running_relay_off: 'Motor running with the hub relay OFF',
  single_phase:            'Single-phasing · motor stopped',
  current_imbalance:       'Phase currents unbalanced',
  current_drift:           'Motor current rising',
  short_cycling:           'Motor starting too often',
};

function titleFor(alertType) {
  return TITLES[alertType] || 'Aqua Drops alert';
}

// Owner uids of a device: ownerId today; ownerIds[] too if it is ever added.
function ownersOf(device) {
  const ids = new Set();
  if (device && typeof device.ownerId === 'string' && device.ownerId) ids.add(device.ownerId);
  if (device && Array.isArray(device.ownerIds)) {
    for (const u of device.ownerIds) if (typeof u === 'string' && u) ids.add(u);
  }
  return [...ids];
}

function toMillis(t) {
  if (!t) return null;
  if (typeof t.toMillis === 'function') return t.toMillis();
  if (t instanceof Date) return t.getTime();
  if (typeof t === 'string') { const v = Date.parse(t); return Number.isNaN(v) ? null : v; }
  return null;
}

// Why this alert gets no push at all, or null if it should be pushed.
function skipReason(alert, nowMs) {
  if (!alert || typeof alert.alertType !== 'string') return 'no alertType';
  if (NO_PUSH_TYPES.has(alert.alertType)) return `type ${alert.alertType} is not pushed`;
  if (alert.status && alert.status !== 'active') return `status ${alert.status}`;
  const at = toMillis(alert.createdAt);
  if (at !== null && nowMs - at > MAX_AGE_MS) return 'older than 2 h (uploaded late)';
  return null;
}

// Does this user want this alert type on the phone?
// notifyEnabled default true; notifyTypes default all true (a missing key = true).
function userWants(user, alertType) {
  if (!user) return false;
  if (user.notifyEnabled === false) return false;
  const t = user.notifyTypes;
  if (t && typeof t === 'object' && t[alertType] === false) return false;
  if (user.status && user.status !== 'active') return false;   // pending / suspended owner
  return typeof user.fcmToken === 'string' && user.fcmToken.length > 0;
}

// One FCM message for one token.
function buildMessage({ token, alert, deviceId, alertId, deviceName }) {
  const title = deviceName ? `${deviceName}: ${titleFor(alert.alertType)}` : titleFor(alert.alertType);
  const body = (typeof alert.message === 'string' && alert.message) ? alert.message : titleFor(alert.alertType);
  return {
    token,
    notification: { title, body },
    data: { type: 'alert', deviceId: String(deviceId), alertId: String(alertId), alertType: alert.alertType },
    android: { priority: 'high', notification: { channelId: 'alerts' } },
  };
}

// FCM error codes meaning "this token will never work again".
const DEAD_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

function isDeadToken(error) {
  return !!error && DEAD_TOKEN_CODES.has(error.code);
}

module.exports = {
  NO_PUSH_TYPES, MAX_AGE_MS, TITLES, titleFor, ownersOf, skipReason, userWants, buildMessage, isDeadToken,
};
