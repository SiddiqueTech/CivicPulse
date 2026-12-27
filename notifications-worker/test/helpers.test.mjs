// Tiny local tests for pure helpers. Run: npm test  (node --test test/)
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { __internals } from '../src/index.js';

const {
  base64UrlEncode,
  base64UrlDecodeToBytes,
  base64UrlDecodeJson,
  parseFirestoreValue,
  parseFirestoreDocument,
  isAuthorizedAdmin,
  classifyFcmError,
  inAppNotificationId,
  ACCOUNT_EVENTS,
  EVENTS,
} = __internals;

test('base64url round-trips bytes and JSON (JWT style)', () => {
  const enc = new TextEncoder();
  const encoded = base64UrlEncode(enc.encode('{"alg":"RS256"}'));
  assert.equal(encoded.includes('='), false);
  assert.deepEqual(base64UrlDecodeJson(encoded), { alg: 'RS256' });
  const bytes = new Uint8Array([0, 1, 250, 251, 252, 253, 254, 255]);
  assert.deepEqual(base64UrlDecodeToBytes(base64UrlEncode(bytes)), bytes);
});

test('parses Firestore REST value format', () => {
  assert.equal(parseFirestoreValue({ stringValue: 'Pending' }), 'Pending');
  assert.equal(parseFirestoreValue({ booleanValue: true }), true);
  assert.equal(parseFirestoreValue({ integerValue: '42' }), 42);
  assert.equal(parseFirestoreValue({ nullValue: null }), null);
  assert.deepEqual(
    parseFirestoreValue({ arrayValue: { values: [{ stringValue: 'a' }] } }),
    ['a'],
  );
  assert.deepEqual(
    parseFirestoreDocument({
      fields: {
        citizenId: { stringValue: 'uid1' },
        assignedWorkerId: { nullValue: null },
        adminAuthorized: { booleanValue: false },
      },
    }),
    { citizenId: 'uid1', assignedWorkerId: null, adminAuthorized: false },
  );
  assert.equal(parseFirestoreDocument(null), null);
});

test('admin check requires role + adminAuthorized', () => {
  assert.equal(isAuthorizedAdmin({ role: 'Admin', adminAuthorized: true }), true);
  assert.equal(isAuthorizedAdmin({ role: 'Admin', adminAuthorized: false }), false);
  assert.equal(isAuthorizedAdmin({ role: 'Citizen', adminAuthorized: true }), false);
});

test('event allowlist is exactly the 12 supported events', () => {
  assert.equal(EVENTS.size, 12);
  assert.equal(EVENTS.has('worker_registered'), true);
  assert.equal(EVENTS.has('worker_approved'), true);
  assert.equal(EVENTS.has('worker_rejected'), true);
  assert.equal(EVENTS.has('work_sent_back'), true);
  assert.equal(EVENTS.has('new_report'), true);
  assert.equal(EVENTS.has('test_notification'), true);
  assert.equal(EVENTS.has('anything_else'), false);
});

test('FCM stale-token errors are classified for cleanup', () => {
  const unregistered = JSON.stringify({
    error: {
      status: 'NOT_FOUND',
      details: [{ errorCode: 'UNREGISTERED' }],
    },
  });
  assert.equal(classifyFcmError(404, unregistered).stale, true);
  assert.equal(classifyFcmError(404, unregistered).code, 'UNREGISTERED');
  // INVALID_ARGUMENT can be a payload problem, not a dead token:
  // clearing the token for it would delete a good token every send.
  assert.equal(classifyFcmError(400, '{"error":{"status":"INVALID_ARGUMENT"}}').stale, false);
  // Transient/server errors must NOT delete a possibly-good token.
  assert.equal(classifyFcmError(503, '{"error":{"status":"UNAVAILABLE"}}').stale, false);
  assert.equal(classifyFcmError(500, 'not json').stale, false);
});

test('admin in-app notification ids dedupe retries but allow repeats', () => {
  const report = { updatedAt: '2026-12-26T07:00:00.000Z' };
  const a = inAppNotificationId('new_report', 'REP-1', 'admin1', report);
  const retry = inAppNotificationId('new_report', 'REP-1', 'admin1', report);
  assert.equal(a, retry);
  const later = inAppNotificationId('new_report', 'REP-1', 'admin1', {
    updatedAt: '2026-12-26T08:00:00.000Z',
  });
  assert.notEqual(a, later);
  assert.notEqual(a, inAppNotificationId('new_report', 'REP-1', 'admin2', report));
});

test('account events are exactly the non-report events', () => {
  assert.deepEqual(
    [...ACCOUNT_EVENTS].sort(),
    ['test_notification', 'worker_approved', 'worker_registered', 'worker_rejected'],
  );
});

// --- Smart Critical Detection (v15) ---
const {
  evaluateCriticalCluster,
  shouldPushCritical,
  criticalDedupeKey,
  haversineMeters,
} = __internals;

const NOW = Date.parse('2026-12-26T14:00:00.000Z');
function mkReport(id, { category = 'Water Supply', latOff = 0, minsAgo = 10, citizen = 'a', status = 'Reported' } = {}) {
  return {
    reportId: id,
    category,
    citizenId: citizen,
    status,
    createdAt: new Date(NOW - minsAgo * 60000).toISOString(),
    location: { latitude: 30.67 + latOff, longitude: 73.10, address: 'Main St' },
  };
}

test('critical: 4 water reports, 4 citizens, same area', () => {
  const reports = [
    mkReport('r1', { citizen: 'a', minsAgo: 50 }),
    mkReport('r2', { citizen: 'b', minsAgo: 35, latOff: 0.001 }),
    mkReport('r3', { citizen: 'c', minsAgo: 20, latOff: 0.002 }),
    mkReport('r4', { citizen: 'd', minsAgo: 5, latOff: 0.0015 }),
  ];
  const result = evaluateCriticalCluster(reports[3], reports, NOW);
  assert.equal(result.level, 'critical');
  assert.equal(result.reportCount, 4);
  assert.match(result.explanation, /4 Water Supply reports/);
});

test('critical: far away / old / resolved reports do not cluster', () => {
  const seed = mkReport('r4', { citizen: 'd', minsAgo: 5 });
  const others = [
    mkReport('r1', { citizen: 'a', latOff: 0.02 }),
    mkReport('r2', { citizen: 'b', minsAgo: 300 }),
    mkReport('r3', { citizen: 'c', status: 'Resolved', latOff: 0.001 }),
  ];
  const result = evaluateCriticalCluster(seed, others, NOW);
  assert.equal(result.reportCount, 1);
  assert.equal(result.level, 'normal');
});

test('critical: missing coordinates return null', () => {
  const seed = { reportId: 'x', category: 'Gas', citizenId: 'a', status: 'Reported', createdAt: new Date(NOW).toISOString(), location: { latitude: 0, longitude: 0 } };
  assert.equal(evaluateCriticalCluster(seed, [], NOW), null);
});

test('critical: dedupe key stable in bucket; push only on escalation', () => {
  const a = criticalDedupeKey(30.6701, 73.1001, 'Water Supply', NOW);
  const b = criticalDedupeKey(30.6704, 73.1003, 'Water Supply', NOW + 20 * 60000);
  assert.equal(a, b);
  assert.equal(shouldPushCritical(null, { reportCount: 4, riskScore: 70 }), true);
  const existing = { status: 'active', lastPushCount: 4, lastPushScore: 70 };
  assert.equal(shouldPushCritical(existing, { reportCount: 5, riskScore: 74 }), false);
  assert.equal(shouldPushCritical(existing, { reportCount: 6, riskScore: 76 }), true);
  assert.ok(Math.abs(haversineMeters(30.67, 73.10, 30.671, 73.10) - 111) < 2);
});


// --- v16: test_notification + diagnostics ---
const {
  validateNotifyBody,
  diagnosticReason,
  authorizeAndResolveRecipients,
  notificationText,
} = __internals;

test('test_notification needs no reportId; report events still do', () => {
  assert.deepEqual(validateNotifyBody({ event: 'test_notification' }), {
    event: 'test_notification',
    reportId: '',
    workerUid: '',
  });
  // Client-sent recipient fields are dropped by validation.
  assert.deepEqual(
    validateNotifyBody({ event: 'test_notification', recipientUid: 'victim' }),
    { event: 'test_notification', reportId: '', workerUid: '' },
  );
  assert.deepEqual(
    validateNotifyBody({ event: 'new_report', reportId: 'REP-1' }),
    { event: 'new_report', reportId: 'REP-1', workerUid: '' },
  );
  assert.throws(() => validateNotifyBody({ event: 'new_report' }), /reportId/);
  assert.throws(() => validateNotifyBody({ event: 'nope', reportId: 'x' }), /Unknown/);
  assert.throws(
    () => validateNotifyBody({ event: 'new_report', reportId: 'a/b' }),
    /reportId/,
  );
});

test('test_notification recipient is always the caller (self-only)', async () => {
  const caller = { role: 'Admin', adminAuthorized: true, fcmToken: 'tok' };
  const { recipientUids, knownUsers } = await authorizeAndResolveRecipients({
    env: {},
    projectId: 'p',
    accessToken: 't',
    event: 'test_notification',
    report: {},
    callerUid: 'admin1',
    caller,
    // Even if a recipient were smuggled into ctx, it is not read.
    recipientUid: 'victim',
  });
  assert.deepEqual(recipientUids, ['admin1']);
  assert.equal(knownUsers.get('admin1'), caller);
});

test('new_report still denies a caller who is not the report citizen', async () => {
  await assert.rejects(
    authorizeAndResolveRecipients({
      env: {},
      projectId: 'p',
      accessToken: 't',
      event: 'new_report',
      report: { citizenId: 'citizen1' },
      callerUid: 'someone-else',
      caller: { role: 'Citizen' },
    }),
    /Not allowed/,
  );
});

test('diagnostic reason separates no-recipient / no-token / FCM failure', () => {
  assert.equal(
    diagnosticReason({ recipients: 1, sent: 1, noToken: 0, fcmFailed: 0 }),
    'sent',
  );
  assert.equal(
    diagnosticReason({ recipients: 0, sent: 0, noToken: 0, fcmFailed: 0 }),
    'no_recipients',
  );
  assert.equal(
    diagnosticReason({ recipients: 1, sent: 0, noToken: 1, fcmFailed: 0 }),
    'no_token_registered',
  );
  assert.equal(
    diagnosticReason({ recipients: 1, sent: 0, noToken: 0, fcmFailed: 1 }),
    'fcm_failed',
  );
});

test('test notification text is a plain self-test message', () => {
  const text = notificationText('test_notification', {}, '');
  assert.match(text.title, /test notification/i);
  assert.match(text.body, /working on this device/i);
  // Test event never creates an in-app notification.
  assert.equal(ACCOUNT_EVENTS.has('test_notification'), true);
});

// --- v17: HTTP 500 diagnostics (never a bare 500) ---
import { generateKeyPairSync } from 'node:crypto';
const {
  HttpError,
  diagnosticErrorBody,
  normalizePrivateKey,
  getServiceAccount,
  getAccessToken,
  firestoreGetDoc,
} = __internals;

test('diagnostic body always carries counts + reason + stage', () => {
  const body = diagnosticErrorBody(
    new HttpError(500, 'x', 'oauth', 'oauth_invalid_grant'),
  );
  assert.equal(body.ok, false);
  assert.equal(body.stage, 'oauth');
  assert.equal(body.reason, 'oauth_invalid_grant');
  assert.equal(body.sent, 0);
  const unknown = diagnosticErrorBody(new Error('boom secret stuff'));
  assert.equal(unknown.reason, 'internal_error');
  assert.equal(unknown.error, 'Internal error'); // never leaks internals
});

test('malformed service-account secret -> staged config error, not throw-500', () => {
  assert.throws(
    () => getServiceAccount({ FIREBASE_SERVICE_ACCOUNT_JSON: 'not json' }),
    (e) => e.stage === 'config' && e.reason === 'bad_service_account_secret',
  );
  assert.throws(
    () => getServiceAccount({}),
    (e) => e.reason === 'missing_service_account_secret',
  );
  assert.throws(
    () =>
      getServiceAccount({
        FIREBASE_SERVICE_ACCOUNT_JSON: JSON.stringify({
          client_email: 'a@b.c',
          private_key: 'garbage',
        }),
      }),
    (e) => e.reason === 'malformed_private_key',
  );
});

test('escaped \\n private key is normalized and signs a JWT', async () => {
  const { privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const pem = privateKey.export({ type: 'pkcs8', format: 'pem' });
  const escaped = pem.replace(/\n/g, '\\n'); // literal backslash-n paste
  assert.equal(normalizePrivateKey(escaped), pem.trim());
  const sa = getServiceAccount({
    FIREBASE_SERVICE_ACCOUNT_JSON: JSON.stringify({
      client_email: 'svc@example.iam.gserviceaccount.com',
      private_key: escaped,
      token_uri: 'https://oauth2.googleapis.com/token',
    }),
  });
  // OAuth endpoint mocked: proves signing worked with the escaped key.
  const realFetch = globalThis.fetch;
  globalThis.fetch = async () =>
    new Response(JSON.stringify({ access_token: 'tok', expires_in: 3600 }), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });
  try {
    const token = await getAccessToken({
      FIREBASE_SERVICE_ACCOUNT_JSON: JSON.stringify(sa),
    });
    assert.equal(token, 'tok');
  } finally {
    globalThis.fetch = realFetch;
  }
});

test('OAuth failure -> staged oauth error with Google error name', async () => {
  const { privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const pem = privateKey.export({ type: 'pkcs8', format: 'pem' });
  __internals._resetAccessTokenCache();
  const realFetch = globalThis.fetch;
  globalThis.fetch = async () =>
    new Response(JSON.stringify({ error: 'invalid_grant' }), { status: 400 });
  try {
    await assert.rejects(
      getAccessToken({
        FIREBASE_SERVICE_ACCOUNT_JSON: JSON.stringify({
          client_email: 'svc2@example.iam.gserviceaccount.com',
          private_key: pem,
        }),
      }),
      (e) => e.stage === 'oauth' && e.reason === 'oauth_invalid_grant',
    );
  } finally {
    globalThis.fetch = realFetch;
  }
});

test('Firestore 403 -> staged firestore error', async () => {
  const realFetch = globalThis.fetch;
  globalThis.fetch = async () => new Response('{}', { status: 403 });
  try {
    await assert.rejects(
      firestoreGetDoc({}, 'proj', 'tok', 'users/x'),
      (e) => e.stage === 'firestore' && e.reason === 'firestore_read_http_403',
    );
  } finally {
    globalThis.fetch = realFetch;
  }
});

test('computeCityStats: In Progress counts Start-only', () => {
  const { computeCityStats, normalizeReportStatus } = __internals;
  assert.equal(normalizeReportStatus('in_progress'), 'In progress');
  const stats = computeCityStats(
    [
      { status: 'Reported', category: 'Roads', departmentId: 'roads' },
      { status: 'Verified', category: 'Roads', departmentId: 'roads' },
      { status: 'Assigned', category: 'Water', departmentId: 'water' },
      { status: 'Accepted', category: 'Water', departmentId: 'water' },
      { status: 'In progress', category: 'Water', departmentId: 'water' },
      { status: 'Resolved', category: 'Gas', departmentId: 'gas' },
      { status: 'Rejected', category: 'Gas', departmentId: 'gas' },
    ],
    3, // previously deleted rejected reports are preserved
  );
  assert.equal(stats.inProgressCount, 1);
  assert.equal(stats.assignedCount, 1);
  assert.equal(stats.acceptedCount, 1);
  assert.equal(stats.rejectedCount, 4);
  assert.equal(stats.rejectedDeletedCount, 3);
  assert.equal(stats.totalReports, 10);
  assert.equal(stats.departmentCounts.water.inProgress, 1);
  assert.equal(stats.departmentCounts.water.assigned, 2);
  assert.equal(stats.categoryCounts.Water, 3);
});

// --- v20: all missing notification scenarios ---
// Stub the Firestore admin query (role == Admin) used by
// authorizeAndResolveRecipients; no network in tests.
function mockAdminQuery() {
  const original = globalThis.fetch;
  globalThis.fetch = async () => ({
    ok: true,
    status: 200,
    json: async () => [
      {
        document: {
          name: 'projects/p/databases/(default)/documents/users/admin1',
          fields: {
            role: { stringValue: 'Admin' },
            adminAuthorized: { booleanValue: true },
            fcmToken: { stringValue: 'admin-token' },
          },
        },
      },
      {
        document: {
          name: 'projects/p/databases/(default)/documents/users/admin2',
          fields: {
            role: { stringValue: 'Admin' },
            adminAuthorized: { booleanValue: false },
          },
        },
      },
    ],
  });
  return () => {
    globalThis.fetch = original;
  };
}

const adminCaller = { role: 'Admin', adminAuthorized: true };
const baseCtx = { env: {}, projectId: 'p', accessToken: 't' };

test('v20 validate: account events need no report, worker decision needs workerUid', () => {
  assert.deepEqual(validateNotifyBody({ event: 'worker_registered' }), {
    event: 'worker_registered',
    reportId: '',
    workerUid: '',
  });
  assert.deepEqual(
    validateNotifyBody({ event: 'worker_approved', workerUid: 'w1' }),
    { event: 'worker_approved', reportId: '', workerUid: 'w1' },
  );
  assert.throws(
    () => validateNotifyBody({ event: 'worker_approved' }),
    /workerUid/,
  );
  assert.throws(
    () => validateNotifyBody({ event: 'worker_rejected', workerUid: 'a/b' }),
    /workerUid/,
  );
});

test('v20 new pending worker registration notifies authorized admins only', async () => {
  const restore = mockAdminQuery();
  try {
    const { recipients, recipientUids } = await authorizeAndResolveRecipients({
      ...baseCtx,
      event: 'worker_registered',
      report: {},
      callerUid: 'worker1',
      caller: { role: 'Worker', workerApproved: false, status: 'Pending' },
      subject: { role: 'Worker', workerApproved: false, status: 'Pending' },
    });
    assert.deepEqual(recipientUids, ['admin1']); // admin2 not authorized
    assert.equal(recipients[0].audience, 'admin');
    assert.equal(recipients[0].push, true);
    assert.equal(recipients[0].inApp, true);
    // Approved worker / citizen cannot announce a registration.
    await assert.rejects(
      authorizeAndResolveRecipients({
        ...baseCtx,
        event: 'worker_registered',
        report: {},
        callerUid: 'worker1',
        caller: { role: 'Worker', workerApproved: true, status: 'Active' },
      }),
      /Not allowed/,
    );
    await assert.rejects(
      authorizeAndResolveRecipients({
        ...baseCtx,
        event: 'worker_registered',
        report: {},
        callerUid: 'citizen1',
        caller: { role: 'Citizen', status: 'Active' },
      }),
      /Not allowed/,
    );
  } finally {
    restore();
  }
});

test('v20 worker approve/reject push goes to that worker, state verified', async () => {
  const approved = await authorizeAndResolveRecipients({
    ...baseCtx,
    event: 'worker_approved',
    report: {},
    callerUid: 'admin1',
    caller: adminCaller,
    workerUid: 'worker1',
    subject: { role: 'Worker', workerApproved: true, status: 'Active' },
  });
  assert.deepEqual(approved.recipientUids, ['worker1']);
  assert.equal(approved.recipients[0].inApp, true);
  const rejected = await authorizeAndResolveRecipients({
    ...baseCtx,
    event: 'worker_rejected',
    report: {},
    callerUid: 'admin1',
    caller: adminCaller,
    workerUid: 'worker1',
    subject: { role: 'Worker', workerApproved: false, status: 'Rejected' },
  });
  assert.deepEqual(rejected.recipientUids, ['worker1']);
  // State mismatch or non-admin caller is denied (no spoofed pushes).
  await assert.rejects(
    authorizeAndResolveRecipients({
      ...baseCtx,
      event: 'worker_approved',
      report: {},
      callerUid: 'admin1',
      caller: adminCaller,
      workerUid: 'worker1',
      subject: { role: 'Worker', workerApproved: false, status: 'Pending' },
    }),
    /Not allowed/,
  );
  await assert.rejects(
    authorizeAndResolveRecipients({
      ...baseCtx,
      event: 'worker_approved',
      report: {},
      callerUid: 'citizen1',
      caller: { role: 'Citizen' },
      workerUid: 'worker1',
      subject: { role: 'Worker', workerApproved: true, status: 'Active' },
    }),
    /Not allowed/,
  );
});

test('v20 assign notifies worker (push) and citizen (push + in-app)', async () => {
  const { recipients } = await authorizeAndResolveRecipients({
    ...baseCtx,
    event: 'worker_assigned',
    report: { citizenId: 'citizen1', assignedWorkerId: 'worker1', status: 'Assigned' },
    callerUid: 'admin1',
    caller: adminCaller,
  });
  const byAudience = Object.fromEntries(recipients.map((r) => [r.audience, r]));
  assert.equal(byAudience.worker.uid, 'worker1');
  assert.equal(byAudience.worker.push, true);
  assert.equal(byAudience.worker.inApp, false); // app transaction wrote it
  assert.equal(byAudience.citizen.uid, 'citizen1');
  assert.equal(byAudience.citizen.push, true);
  assert.equal(byAudience.citizen.inApp, true);
});

test('v20 resolved notifies citizen and worker; send-back notifies worker', async () => {
  const report = {
    citizenId: 'citizen1',
    assignedWorkerId: 'worker1',
    status: 'Resolved',
  };
  const resolved = await authorizeAndResolveRecipients({
    ...baseCtx,
    event: 'report_resolved',
    report,
    callerUid: 'admin1',
    caller: adminCaller,
  });
  assert.deepEqual(resolved.recipientUids.sort(), ['citizen1', 'worker1']);
  assert.equal(
    resolved.recipients.find((r) => r.audience === 'worker').inApp,
    true,
  );
  const sentBack = await authorizeAndResolveRecipients({
    ...baseCtx,
    event: 'work_sent_back',
    report: { ...report, status: 'In progress' },
    callerUid: 'admin1',
    caller: adminCaller,
  });
  assert.deepEqual(sentBack.recipientUids, ['worker1']);
  assert.equal(sentBack.recipients[0].inApp, true);
  await assert.rejects(
    authorizeAndResolveRecipients({
      ...baseCtx,
      event: 'work_sent_back',
      report: { ...report, status: 'Submitted for verification' },
      callerUid: 'admin1',
      caller: adminCaller,
    }),
    /Not allowed/,
  );
});

test('v20 worker Accept/Start informs admins too; admin verify stays citizen-only', async () => {
  const restore = mockAdminQuery();
  try {
    for (const status of ['Accepted', 'In progress']) {
      const { recipients } = await authorizeAndResolveRecipients({
        ...baseCtx,
        event: 'status_changed',
        report: { citizenId: 'citizen1', assignedWorkerId: 'worker1', status },
        callerUid: 'worker1',
        caller: { role: 'Worker', workerApproved: true },
      });
      assert.deepEqual(
        recipients.map((r) => r.uid).sort(),
        ['admin1', 'citizen1'],
      );
      assert.equal(
        recipients.find((r) => r.audience === 'admin').inApp,
        true,
      );
    }
    const verify = await authorizeAndResolveRecipients({
      ...baseCtx,
      event: 'status_changed',
      report: { citizenId: 'citizen1', assignedWorkerId: null, status: 'Verified' },
      callerUid: 'admin1',
      caller: adminCaller,
    });
    assert.deepEqual(verify.recipientUids, ['citizen1']);
  } finally {
    restore();
  }
});

test('v20 new report: admins push, citizen in-app confirmation only', async () => {
  const restore = mockAdminQuery();
  try {
    const { recipients } = await authorizeAndResolveRecipients({
      ...baseCtx,
      event: 'new_report',
      report: { citizenId: 'citizen1', status: 'Reported' },
      callerUid: 'citizen1',
      caller: { role: 'Citizen' },
    });
    const citizen = recipients.find((r) => r.audience === 'citizen');
    assert.equal(citizen.push, false);
    assert.equal(citizen.inApp, true);
    assert.equal(citizen.inAppType, 'report_submitted');
    const admin = recipients.find((r) => r.audience === 'admin');
    assert.equal(admin.push, true);
    assert.equal(admin.inApp, true);
  } finally {
    restore();
  }
});

test('v20 notification text differs by audience', () => {
  const report = { category: 'Water Supply', status: 'Assigned' };
  assert.match(
    notificationText('worker_assigned', report, 'REP-1', 'citizen').title,
    /Worker assigned/,
  );
  assert.match(
    notificationText('worker_assigned', report, 'REP-1', 'worker').title,
    /New task/,
  );
  assert.match(
    notificationText('report_resolved', report, 'REP-1', 'worker').title,
    /Work approved/,
  );
  assert.match(
    notificationText('worker_registered', {}, '', 'admin', {
      name: 'Ali',
      departmentName: 'Water Supply',
    }).body,
    /Ali \(Water Supply\).*Approval is pending/,
  );
  assert.match(
    notificationText('new_report', report, 'REP-1', 'citizen').title,
    /Report submitted/,
  );
});

test('v21 computeCityStats canonicalizes legacy department names', () => {
  const { computeCityStats, canonicalDepartmentId, reportDepartmentId } =
    __internals;
  assert.equal(canonicalDepartmentId('Water Supply'), 'water');
  assert.equal(canonicalDepartmentId('Roads & Infrastructure'), 'roads');
  assert.equal(canonicalDepartmentId('Public Safety'), 'public_safety');
  assert.equal(
    reportDepartmentId({ category: 'Road Maintenance' }),
    'roads',
  );
  const stats = computeCityStats([
    { status: 'Resolved', category: 'Water Supply', department: 'Water Supply' },
    { status: 'In progress', category: 'Drainage', departmentId: 'water' },
    { status: 'Reported', category: 'Road Maintenance' },
    { status: 'Verified', category: 'Other', departmentId: 'parks_and_gardens' },
  ]);
  assert.equal(stats.departmentCounts.water.total, 2);
  assert.equal(stats.departmentCounts.roads.total, 1);
  assert.equal(stats.departmentCounts.parks_and_gardens.total, 1);
});
