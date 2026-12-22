// Tests firestore.rules with the Firebase Rules test API (no deploy, no emulator).
const path = require('path'), fs = require('fs');
const FT = process.argv[2];
const rules = fs.readFileSync(process.argv[3], 'utf8');
const { requireAuth } = require(path.join(FT, 'lib/requireAuth'));
const apiv2 = require(path.join(FT, 'lib/apiv2'));
const D = '/databases/(default)/documents';
const USERS = {
  A: { role: 'owner', status: 'active' }, L: { role: 'owner' }, N: { status: 'active' },
  P: { role: 'owner', status: 'pending' }, I: { role: 'owner', status: 'inactive' },
  R: { role: 'owner', status: 'rejected' }, S: { role: 'super_admin' },
};
const DEVICES = { dA: { ownerId: 'A' }, dP: { ownerId: 'P' }, dI: { ownerId: 'I' }, dL: { ownerId: 'L' }, dN: { ownerId: 'N' }, free: { ownerId: '' } };
function mocks() {
  const m = [];
  for (const [u, d] of Object.entries(USERS)) m.push({ function: 'get', args: [{ exactValue: `${D}/users/${u}` }], result: { value: { data: d } } });
  m.push({ function: 'get', args: [{ exactValue: `${D}/users/hubuid` }], result: { undefined: {} } });
  for (const [k, d] of Object.entries(DEVICES)) m.push({ function: 'get', args: [{ exactValue: `${D}/devices/${k}` }], result: { value: { data: d } } });
  m.push({ function: 'get', args: [{ exactValue: `${D}/claims/ABC234` }], result: { value: { data: { deviceId: 'free' } } } });
  return m;
}
const who = (u) => u === null ? null : u === 'hub' ? { uid: 'hubuid', token: { email: 'hub@aquadrops.com' } } : { uid: u, token: { email: `${u}@x.com` } };
const T = [];
function t(name, expect, user, method, p, data, existing) {
  const request = { auth: who(user), path: `${D}/${p}`, method };
  if (data) request.resource = { data };
  const tc = { expectation: expect, request, functionMocks: mocks() };
  if (existing) tc.resource = { data: existing };
  T.push({ name, tc });
}
const pend = { name: 'n', email: 'e', phone: '1', role: 'owner', status: 'pending', language: 'en', createdAt: 1, updatedAt: 1 };
// a. sign-up
t('a1 self sign-up pending owner', 'ALLOW', 'P', 'create', 'users/P', pend);
t('a2 sign-up as active', 'DENY', 'P', 'create', 'users/P', { ...pend, status: 'active' });
t('a3 sign-up as super_admin', 'DENY', 'P', 'create', 'users/P', { ...pend, role: 'super_admin' });
t('a4 sign-up extra field', 'DENY', 'P', 'create', 'users/P', { ...pend, ownerOf: 'x' });
t('a5 create someone else', 'DENY', 'P', 'create', 'users/Q', pend);
t('a6 read own pending doc', 'ALLOW', 'P', 'get', 'users/P', null, USERS.P);
// b. approve
t('b1 admin approves', 'ALLOW', 'S', 'update', 'users/P', { ...USERS.P, status: 'active' }, USERS.P);
t('b2 admin suspends', 'ALLOW', 'S', 'update', 'users/A', { ...USERS.A, status: 'inactive' }, USERS.A);
// c. pending owner
t('c1 pending get own device', 'DENY', 'P', 'get', 'devices/dP', null, DEVICES.dP);
t('c2 pending get unclaimed hub', 'DENY', 'P', 'get', 'devices/free', null, DEVICES.free);
t('c3 pending claim hub', 'DENY', 'P', 'update', 'devices/free', { ownerId: 'P', claimCode: 'ABC234' }, DEVICES.free);
t('c4 pending read status', 'DENY', 'P', 'get', 'devices/dP/status/current', null, {});
t('c5 rejected get own device', 'DENY', 'R', 'get', 'devices/dP', null, { ownerId: 'R' });
t('c6 active get own device', 'ALLOW', 'A', 'get', 'devices/dA', null, DEVICES.dA);
t('c7 legacy owner (no status)', 'ALLOW', 'L', 'get', 'devices/dL', null, DEVICES.dL);
t('c8 legacy owner (no role)', 'ALLOW', 'N', 'get', 'devices/dN', null, DEVICES.dN);
t('c9 active claim with code', 'ALLOW', 'A', 'update', 'devices/free', { ownerId: 'A', claimCode: 'ABC234' }, DEVICES.free);
t('c10 active get unclaimed hub', 'ALLOW', 'A', 'get', 'devices/free', null, DEVICES.free);
t('c11 active read status', 'ALLOW', 'A', 'get', 'devices/dA/status/current', null, {});
t('c12 active send command', 'ALLOW', 'A', 'create', 'devices/dA/commands/c1', { commandType: 'motor_on' });
t('c13 active write config', 'ALLOW', 'A', 'update', 'devices/dA/config/settings', { minLevelPercent: 30 }, { minLevelPercent: 25 });
// d. own role/status
t('d1 owner sets own status', 'DENY', 'P', 'update', 'users/P', { ...USERS.P, status: 'active' }, USERS.P);
t('d2 owner sets own role', 'DENY', 'A', 'update', 'users/A', { ...USERS.A, role: 'super_admin' }, USERS.A);
t('d3 owner edits own name', 'ALLOW', 'A', 'update', 'users/A', { ...USERS.A, name: 'New' }, USERS.A);
// n. phone push fields (2.6.0)
t('n1 owner turns own push off', 'ALLOW', 'A', 'update', 'users/A', { ...USERS.A, notifyEnabled: false }, USERS.A);
t('n2 owner sets own notifyTypes', 'ALLOW', 'A', 'update', 'users/A', { ...USERS.A, notifyTypes: { dry_run_detected: false } }, USERS.A);
t('n3 owner saves own fcmToken', 'ALLOW', 'A', 'update', 'users/A', { ...USERS.A, fcmToken: 'T2' }, { ...USERS.A, fcmToken: 'T1' });
t('n4 owner edits another fcmToken', 'DENY', 'A', 'update', 'users/L', { ...USERS.L, fcmToken: 'X' }, { ...USERS.L, fcmToken: 'T' });
t('n5 owner edits another notifyTypes', 'DENY', 'A', 'update', 'users/L', { ...USERS.L, notifyTypes: { a: false } }, USERS.L);
t('n6 owner reads another user doc', 'DENY', 'A', 'get', 'users/L', null, USERS.L);
t('n7 admin edits another fcmToken', 'DENY', 'S', 'update', 'users/A', { ...USERS.A, fcmToken: 'X' }, { ...USERS.A, fcmToken: 'T' });
t('n8 admin turns off another user push', 'DENY', 'S', 'update', 'users/A', { ...USERS.A, notifyEnabled: false }, USERS.A);
t('n9 admin approves user who has a token', 'ALLOW', 'S', 'update', 'users/P', { ...USERS.P, fcmToken: 'T', status: 'active' }, { ...USERS.P, fcmToken: 'T' });
t('n10 admin edits own token', 'ALLOW', 'S', 'update', 'users/S', { ...USERS.S, fcmToken: 'T' }, USERS.S);
// e. suspended
t('e1 suspended get own device', 'DENY', 'I', 'get', 'devices/dI', null, DEVICES.dI);
t('e2 suspended read alerts', 'DENY', 'I', 'list', 'devices/dI/alerts/x', null, {});
t('e3 suspended send command', 'DENY', 'I', 'create', 'devices/dI/commands/c1', { commandType: 'motor_on' });
// f. super admin monitor-only
t('f1 admin create command', 'DENY', 'S', 'create', 'devices/dA/commands/c1', { commandType: 'motor_on' });
t('f2 admin update command', 'DENY', 'S', 'update', 'devices/dA/commands/c1', { status: 'failed' }, { status: 'pending' });
t('f3 admin edit config', 'DENY', 'S', 'update', 'devices/dA/config/settings', { minLevelPercent: 10 }, { minLevelPercent: 25 });
t('f4 admin write status', 'DENY', 'S', 'update', 'devices/dA/status/current', { motorState: 'idle' }, {});
t('f5 admin create default config', 'ALLOW', 'S', 'create', 'devices/dA/config/settings', { minLevelPercent: 25 });
t('f6 admin read status', 'ALLOW', 'S', 'get', 'devices/dA/status/current', null, {});
t('f7 admin read commands', 'ALLOW', 'S', 'get', 'devices/dA/commands/c1', null, {});
t('f8 admin update device root', 'ALLOW', 'S', 'update', 'devices/dA', { ownerId: '' }, DEVICES.dA);
t('f9 admin create device root', 'ALLOW', 'S', 'create', 'devices/new1', { ownerId: 'A' });
// g. hub firmware paths
t('g1 hub writes status', 'ALLOW', 'hub', 'update', 'devices/dA/status/current', { motorState: 'idle' }, {});
t('g2 hub creates device', 'ALLOW', 'hub', 'create', 'devices/new2', { ownerId: '' });
t('g3 hub updates device root', 'ALLOW', 'hub', 'update', 'devices/dA', { ownerId: 'A', hubOnline: true }, DEVICES.dA);
t('g4 hub publishes claim code', 'ALLOW', 'hub', 'create', 'claims/XYZ234', { deviceId: 'dA' });
t('g5 hub reads config', 'ALLOW', 'hub', 'get', 'devices/dA/config/settings', null, {});
t('g6 hub reads command', 'ALLOW', 'hub', 'get', 'devices/dA/commands/c1', null, {});
t('g7 hub marks command done', 'ALLOW', 'hub', 'update', 'devices/dA/commands/c1', { status: 'succeeded' }, { status: 'pending' });
t('g8 hub creates alert', 'ALLOW', 'hub', 'create', 'devices/dA/alerts/a1', { alertType: 'tank_full' });
t('g9 hub resolves alert', 'ALLOW', 'hub', 'update', 'devices/dA/alerts/a1', { alertType: 'tank_full', status: 'resolved', resolvedAt: 1 }, { alertType: 'tank_full', status: 'active' });
t('g10 hub reads one alert (2.6.1)', 'ALLOW', 'hub', 'get', 'devices/dA/alerts/a1', null, { alertType: 'tank_full', status: 'resolved' });
t('g11 hub lists alerts', 'DENY', 'hub', 'list', 'devices/dA/alerts/x', null, {});
t('g12 hub deletes alert', 'DENY', 'hub', 'delete', 'devices/dA/alerts/a1', null, { alertType: 'tank_full' });
t('g13 stranger reads alert', 'DENY', 'L', 'get', 'devices/dA/alerts/a1', null, { alertType: 'tank_full' });
// k. owner clears resolved alerts (clearedByOwner / clearedAt)
const resA = { alertType: 'tank_full', status: 'resolved', resolvedAt: 1 };
t('k1 owner acknowledges', 'ALLOW', 'A', 'update', 'devices/dA/alerts/a1', { alertType: 'tank_full', status: 'acknowledged', acknowledgedAt: 2 }, { alertType: 'tank_full', status: 'active' });
t('k2 owner resolves', 'ALLOW', 'A', 'update', 'devices/dA/alerts/a1', { alertType: 'tank_full', status: 'resolved', resolvedAt: 2 }, { alertType: 'tank_full', status: 'active' });
t('k3 owner clears resolved', 'ALLOW', 'A', 'update', 'devices/dA/alerts/a1', { ...resA, clearedByOwner: true, clearedAt: 3 }, resA);
t('k4 owner clears active', 'DENY', 'A', 'update', 'devices/dA/alerts/a1', { alertType: 'tank_full', status: 'active', clearedByOwner: true, clearedAt: 3 }, { alertType: 'tank_full', status: 'active' });
t('k5 owner clears acknowledged', 'DENY', 'A', 'update', 'devices/dA/alerts/a1', { alertType: 'tank_full', status: 'acknowledged', clearedByOwner: true, clearedAt: 3 }, { alertType: 'tank_full', status: 'acknowledged' });
t('k6 owner clears + edits message', 'DENY', 'A', 'update', 'devices/dA/alerts/a1', { ...resA, message: 'x', clearedByOwner: true, clearedAt: 3 }, resA);
t('k7 owner un-clears', 'DENY', 'A', 'update', 'devices/dA/alerts/a1', { ...resA, clearedByOwner: false, clearedAt: 3 }, { ...resA, clearedByOwner: true, clearedAt: 1 });
t('k8 owner edits alertType', 'DENY', 'A', 'update', 'devices/dA/alerts/a1', { alertType: 'x', status: 'resolved' }, resA);
t('k9 owner sets status active', 'DENY', 'A', 'update', 'devices/dA/alerts/a1', { alertType: 'tank_full', status: 'active' }, resA);
t('k10 other owner clears', 'DENY', 'L', 'update', 'devices/dA/alerts/a1', { ...resA, clearedByOwner: true, clearedAt: 3 }, resA);
t('k11 owner deletes alert', 'DENY', 'A', 'delete', 'devices/dA/alerts/a1', null, resA);
t('k12 super admin reads cleared', 'ALLOW', 'S', 'get', 'devices/dA/alerts/a1', null, { ...resA, clearedByOwner: true, clearedAt: 3 });
t('k13 owner reads cleared', 'ALLOW', 'A', 'get', 'devices/dA/alerts/a1', null, { ...resA, clearedByOwner: true, clearedAt: 3 });
t('k14 hub resolves cleared-safe (mask)', 'ALLOW', 'hub', 'update', 'devices/dA/alerts/a1', { ...resA, clearedByOwner: true, resolvedAt: 5 }, { ...resA, clearedByOwner: true });
t('k15 hub sets clearedByOwner', 'DENY', 'hub', 'update', 'devices/dA/alerts/a1', { ...resA, clearedByOwner: false }, { ...resA, clearedByOwner: true });
// l. link check (2.6.2)
t('l1 hub writes linkTest/current', 'ALLOW', 'hub', 'create', 'devices/dA/linkTest/current', { state: 'running' });
t('l2 hub updates linkTest/current', 'ALLOW', 'hub', 'update', 'devices/dA/linkTest/current', { state: 'done' }, { state: 'running' });
t('l3 hub writes another linkTest doc', 'DENY', 'hub', 'create', 'devices/dA/linkTest/other', { state: 'done' });
t('l4 owner reads linkTest', 'ALLOW', 'A', 'get', 'devices/dA/linkTest/current', null, { state: 'done' });
t('l5 admin reads linkTest', 'ALLOW', 'S', 'get', 'devices/dA/linkTest/current', null, { state: 'done' });
t('l6 stranger reads linkTest', 'DENY', 'L', 'get', 'devices/dA/linkTest/current', null, { state: 'done' });
t('l7 owner writes linkTest', 'DENY', 'A', 'update', 'devices/dA/linkTest/current', { state: 'done' }, { state: 'running' });
t('l8 admin writes linkTest', 'DENY', 'S', 'create', 'devices/dA/linkTest/current', { state: 'done' });
t('l9 owner sends link_test_start', 'ALLOW', 'A', 'create', 'devices/dA/commands/c9', { commandType: 'link_test_start' });
t('l10 admin sends link_test_start', 'DENY', 'S', 'create', 'devices/dA/commands/c10', { commandType: 'link_test_start' });
t('g10 hub writes discovery', 'ALLOW', 'hub', 'update', 'devices/dA/discovery/0A1B2C3D', { nodeId: '0A1B2C3D' }, {});
t('g11 hub creates history', 'ALLOW', 'hub', 'create', 'devices/dA/history/h1', { motorState: 'idle' });
t('g12 hub creates motorLog', 'ALLOW', 'hub', 'create', 'devices/dA/motorLogs/m1', { durationSeconds: 5 });
t('g13 hub changes ownerId', 'DENY', 'hub', 'update', 'devices/dA', { ownerId: 'X' }, DEVICES.dA);
// h. firmware/latest (OTA)
const fw = { version: '2.2.0', url: 'https://x', sha256: 'a'.repeat(64), size: 1 };
t('h1 hub reads firmware/latest', 'ALLOW', 'hub', 'get', 'firmware/latest', null, fw);
t('h2 active owner reads', 'ALLOW', 'A', 'get', 'firmware/latest', null, fw);
t('h3 legacy owner (no status) reads', 'ALLOW', 'L', 'get', 'firmware/latest', null, fw);
t('h4 super admin reads', 'ALLOW', 'S', 'get', 'firmware/latest', null, fw);
t('h5 pending owner reads', 'DENY', 'P', 'get', 'firmware/latest', null, fw);
t('h6 suspended owner reads', 'DENY', 'I', 'get', 'firmware/latest', null, fw);
t('h7 signed-out reads', 'DENY', null, 'get', 'firmware/latest', null, fw);
t('h8 owner writes release', 'DENY', 'A', 'update', 'firmware/latest', { ...fw, url: 'https://evil' }, fw);
t('h9 hub writes release', 'DENY', 'hub', 'update', 'firmware/latest', { ...fw, url: 'https://evil' }, fw);
t('h10 super admin writes release', 'ALLOW', 'S', 'update', 'firmware/latest', fw, fw);
t('h11 owner sends ota_update', 'ALLOW', 'A', 'create', 'devices/dA/commands/c9', { commandType: 'ota_update', status: 'pending' });
t('h12 pending owner sends ota_update', 'DENY', 'P', 'create', 'devices/dP/commands/c9', { commandType: 'ota_update', status: 'pending' });

(async () => {
  const acct = require(path.join(FT, 'lib/auth')).getGlobalDefaultAccount();
  await requireAuth({ user: acct.user, tokens: acct.tokens });
  const token = await apiv2.getAccessToken();
  const res = await fetch('https://firebaserules.googleapis.com/v1/projects/water-level-moinitoring:test', {
    method: 'POST', headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ source: { files: [{ name: 'firestore.rules', content: rules }] }, testSuite: { testCases: T.map(x => x.tc) } }),
  });
  const j = await res.json();
  if (!res.ok) { console.log(res.status, JSON.stringify(j).slice(0, 1500)); process.exit(1); }
  let pass = 0;
  j.testResults.forEach((r, i) => {
    const ok = r.state === 'SUCCESS';
    if (ok) pass++;
    console.log(`${ok ? 'PASS' : 'FAIL'}  ${T[i].name}  (expect ${T[i].tc.expectation})${ok ? '' : '  ' + JSON.stringify(r.debugMessages || r.errorPosition || '')}`);
  });
  console.log(`\n${pass}/${T.length} passed`);
})().catch(e => { console.error(e.message); process.exit(1); });
