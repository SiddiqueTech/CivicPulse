// Civic Pulse — free push-notification sender (Cloudflare Worker, free plan).
//
// POST /notify  { event, reportId }   Authorization: Bearer <Firebase ID token>
// POST /notify  { event: 'test_notification' }  (self-only diagnostic push)
// POST /notify  { event: 'worker_registered' }  (pending worker -> admins)
// POST /notify  { event: 'worker_approved'|'worker_rejected', workerUid }
//               (authorized admin -> that worker; state verified server-side)
// GET  /health  -> { ok: true }
//
// Security model:
//  - The caller is authenticated by verifying their Firebase ID token
//    (RS256 signature against Google's securetoken JWKS, aud/iss/exp/sub).
//  - Recipients are derived ONLY on the server from Firestore data.
//    Any recipient/token fields sent by the client are ignored.
//  - The caller must be a participant in the report for the given event
//    (see authorizeAndResolveRecipients).
//  - No secrets in code: FIREBASE_PROJECT_ID is a wrangler var and
//    FIREBASE_SERVICE_ACCOUNT_JSON is a wrangler secret.
//
// Env:
//  FIREBASE_PROJECT_ID            (var, wrangler.toml)
//  FIREBASE_SERVICE_ACCOUNT_JSON  (secret: full service-account JSON string)
//  ALLOWED_ORIGIN                 (optional var; default "*")

const EVENTS = new Set([
  'test_notification',
  'new_report',
  'worker_assigned',
  'status_changed',
  'work_submitted',
  'task_declined',
  'report_resolved',
  'report_rejected',
  'work_sent_back',
  'worker_registered',
  'worker_approved',
  'worker_rejected',
]);

// Events that are not about a report document.
const ACCOUNT_EVENTS = new Set([
  'test_notification',
  'worker_registered',
  'worker_approved',
  'worker_rejected',
]);

const MAX_BODY_BYTES = 4096;
const JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
const OAUTH_SCOPES =
  'https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/firebase.messaging';

// ---------------------------------------------------------------------------
// Small helpers (exported at the bottom as __internals for local unit tests)
// ---------------------------------------------------------------------------

function base64UrlEncode(bytes) {
  let binary = '';
  const arr = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  for (let i = 0; i < arr.length; i++) binary += String.fromCharCode(arr[i]);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function base64UrlDecodeToBytes(str) {
  const b64 = str.replace(/-/g, '+').replace(/_/g, '/');
  const padded = b64 + '='.repeat((4 - (b64.length % 4)) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

function base64UrlDecodeJson(str) {
  return JSON.parse(new TextDecoder().decode(base64UrlDecodeToBytes(str)));
}

function pemToArrayBuffer(pem) {
  const b64 = pem
    .replace(/-----BEGIN [^-]+-----/, '')
    .replace(/-----END [^-]+-----/, '')
    .replace(/\s+/g, '');
  const binary = atob(b64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes.buffer;
}

// Parse one Firestore REST "Value" object into a plain JS value.
function parseFirestoreValue(value) {
  if (value == null || typeof value !== 'object') return null;
  if ('stringValue' in value) return value.stringValue;
  if ('booleanValue' in value) return value.booleanValue;
  if ('integerValue' in value) return Number(value.integerValue);
  if ('doubleValue' in value) return value.doubleValue;
  if ('nullValue' in value) return null;
  if ('timestampValue' in value) return value.timestampValue;
  if ('referenceValue' in value) return value.referenceValue;
  if ('arrayValue' in value) {
    return (value.arrayValue.values || []).map(parseFirestoreValue);
  }
  if ('mapValue' in value) {
    return parseFirestoreFields(value.mapValue.fields || {});
  }
  if ('geoPointValue' in value) return value.geoPointValue;
  if ('bytesValue' in value) return value.bytesValue;
  return null;
}

function parseFirestoreFields(fields) {
  const out = {};
  for (const [key, value] of Object.entries(fields || {})) {
    out[key] = parseFirestoreValue(value);
  }
  return out;
}

// Firestore REST document -> plain object ({} if missing).
function parseFirestoreDocument(doc) {
  if (!doc || typeof doc !== 'object') return null;
  return parseFirestoreFields(doc.fields || {});
}

function shortId(id) {
  return String(id || '').slice(0, 6);
}

// ---------------------------------------------------------------------------
// HTTP / CORS plumbing
// ---------------------------------------------------------------------------

function corsHeaders(env) {
  return {
    'Access-Control-Allow-Origin': env.ALLOWED_ORIGIN || '*',
    'Access-Control-Allow-Methods': 'POST, GET, OPTIONS',
    'Access-Control-Allow-Headers': 'Authorization, Content-Type',
    'Access-Control-Max-Age': '86400',
  };
}

function jsonResponse(env, status, body) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json', ...corsHeaders(env) },
  });
}

class HttpError extends Error {
  constructor(status, message, stage = 'request', reason = null) {
    super(message);
    this.status = status;
    this.stage = stage;
    this.reason = reason || message;
  }
}

// Every failure answers with the same JSON shape the app diagnostics
// card reads (counts + reason + stage), so a server-side failure is
// diagnosable on the phone instead of a bare "HTTP 500". Messages are
// our own fixed strings — never secrets, tokens or uids.
function diagnosticErrorBody(err) {
  const isHttp = err instanceof HttpError;
  return {
    ok: false,
    error: isHttp ? err.message : 'Internal error',
    reason: isHttp ? err.reason : 'internal_error',
    stage: isHttp ? err.stage : 'internal',
    recipients: 0,
    sent: 0,
    failed: 0,
    skipped: 0,
    noToken: 0,
    fcmFailed: 0,
  };
}

// ---------------------------------------------------------------------------
// Firebase ID-token verification (WebCrypto + Google securetoken JWKS)
// ---------------------------------------------------------------------------

let jwksCache = { keys: null, expiresAt: 0 };

async function getJwks() {
  const now = Date.now();
  if (jwksCache.keys && now < jwksCache.expiresAt) return jwksCache.keys;
  let res;
  try {
    res = await fetch(JWKS_URL);
  } catch {
    throw new HttpError(500, 'Could not fetch signing keys', 'auth', 'jwks_fetch_failed');
  }
  if (!res.ok) throw new HttpError(500, 'Could not fetch signing keys', 'auth', 'jwks_fetch_failed');
  const data = await res.json();
  const keys = Array.isArray(data.keys) ? data.keys : [];
  // Cache briefly (30 min); Google rotates these keys.
  jwksCache = { keys, expiresAt: now + 30 * 60 * 1000 };
  return keys;
}

async function verifyIdToken(token, projectId) {
  const parts = String(token || '').split('.');
  if (parts.length !== 3) throw new HttpError(401, 'Invalid ID token');

  let header, payload;
  try {
    header = base64UrlDecodeJson(parts[0]);
    payload = base64UrlDecodeJson(parts[1]);
  } catch {
    throw new HttpError(401, 'Invalid ID token');
  }
  if (header.alg !== 'RS256' || !header.kid) {
    throw new HttpError(401, 'Invalid ID token');
  }

  const nowSec = Math.floor(Date.now() / 1000);
  if (payload.aud !== projectId) throw new HttpError(401, 'Invalid ID token audience');
  if (payload.iss !== `https://securetoken.google.com/${projectId}`) {
    throw new HttpError(401, 'Invalid ID token issuer');
  }
  if (typeof payload.exp !== 'number' || payload.exp <= nowSec) {
    throw new HttpError(401, 'ID token expired');
  }
  if (typeof payload.iat === 'number' && payload.iat > nowSec + 300) {
    throw new HttpError(401, 'Invalid ID token');
  }
  if (!payload.sub || typeof payload.sub !== 'string') {
    throw new HttpError(401, 'Invalid ID token subject');
  }

  const keys = await getJwks();
  const jwk = keys.find((k) => k.kid === header.kid);
  if (!jwk) throw new HttpError(401, 'Unknown ID token signing key');

  const key = await crypto.subtle.importKey(
    'jwk',
    jwk,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['verify'],
  );
  const valid = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    key,
    base64UrlDecodeToBytes(parts[2]),
    new TextEncoder().encode(`${parts[0]}.${parts[1]}`),
  );
  if (!valid) throw new HttpError(401, 'Invalid ID token signature');

  return payload; // payload.sub === caller uid
}

// ---------------------------------------------------------------------------
// Service-account OAuth (JWT -> access token), cached in module scope
// ---------------------------------------------------------------------------

let accessTokenCache = { token: null, expiresAt: 0 };

// The secret is pasted by hand (`wrangler secret put`), so tolerate the
// shapes that paste commonly produces: the raw JSON file, the JSON
// wrapped in quotes (double-encoded), and a private_key whose newlines
// survived as literal "\n" text instead of real line breaks. That
// last one is fatal if unhandled: atob() throws on the backslashes and
// every /notify dies as an unexplained HTTP 500.
function normalizePrivateKey(key) {
  return String(key || '')
    .replace(/\\r\\n/g, '\n')
    .replace(/\\n/g, '\n')
    .trim();
}

function getServiceAccount(env) {
  if (!env.FIREBASE_SERVICE_ACCOUNT_JSON) {
    throw new HttpError(
      500,
      'Server not configured: missing service account secret',
      'config',
      'missing_service_account_secret',
    );
  }
  let sa;
  try {
    sa = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON);
    if (typeof sa === 'string') sa = JSON.parse(sa); // double-encoded paste
  } catch {
    throw new HttpError(
      500,
      'Server not configured: bad service account secret',
      'config',
      'bad_service_account_secret',
    );
  }
  if (!sa || !sa.client_email || !sa.private_key) {
    throw new HttpError(
      500,
      'Server not configured: incomplete service account',
      'config',
      'incomplete_service_account',
    );
  }
  sa.private_key = normalizePrivateKey(sa.private_key);
  if (!sa.private_key.includes('BEGIN') || !sa.private_key.includes('PRIVATE KEY')) {
    throw new HttpError(
      500,
      'Server not configured: service account private key malformed',
      'config',
      'malformed_private_key',
    );
  }
  return sa;
}

async function signServiceAccountJwt(sa) {
  const tokenUri = sa.token_uri || 'https://oauth2.googleapis.com/token';
  const nowSec = Math.floor(Date.now() / 1000);
  const header = { alg: 'RS256', typ: 'JWT' };
  const claims = {
    iss: sa.client_email,
    scope: OAUTH_SCOPES,
    aud: tokenUri,
    iat: nowSec,
    exp: nowSec + 3600,
  };
  const enc = new TextEncoder();
  const signingInput =
    `${base64UrlEncode(enc.encode(JSON.stringify(header)))}.` +
    `${base64UrlEncode(enc.encode(JSON.stringify(claims)))}`;

  let signature;
  try {
    const key = await crypto.subtle.importKey(
      'pkcs8',
      pemToArrayBuffer(sa.private_key),
      { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
      false,
      ['sign'],
    );
    signature = await crypto.subtle.sign(
      'RSASSA-PKCS1-v1_5',
      key,
      enc.encode(signingInput),
    );
  } catch {
    throw new HttpError(
      500,
      'Could not sign service-account token (check the secret private key)',
      'config',
      'private_key_sign_failed',
    );
  }
  return { jwt: `${signingInput}.${base64UrlEncode(signature)}`, tokenUri };
}

async function getAccessToken(env) {
  const now = Date.now();
  if (accessTokenCache.token && now < accessTokenCache.expiresAt - 60_000) {
    return accessTokenCache.token;
  }
  const sa = getServiceAccount(env);
  const { jwt, tokenUri } = await signServiceAccountJwt(sa);
  let res;
  try {
    res = await fetch(tokenUri, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion: jwt,
      }),
    });
  } catch {
    throw new HttpError(500, 'Could not reach Google OAuth', 'oauth', 'oauth_unreachable');
  }
  if (!res.ok) {
    // Google's error NAME (e.g. invalid_grant) is safe to surface and
    // separates a revoked/wrong key from a clock/scope problem.
    let googleError = '';
    try {
      const errBody = await res.json();
      googleError = String(errBody.error || '').replace(/[^a-z_]/g, '').slice(0, 40);
    } catch { /* non-JSON body */ }
    throw new HttpError(
      500,
      `Could not authenticate to Firebase${googleError ? ` (${googleError})` : ''}`,
      'oauth',
      googleError ? `oauth_${googleError}` : 'oauth_failed',
    );
  }
  const data = await res.json();
  if (!data.access_token) {
    throw new HttpError(500, 'Could not authenticate to Firebase', 'oauth', 'oauth_no_token');
  }
  accessTokenCache = {
    token: data.access_token,
    expiresAt: now + (Number(data.expires_in) || 3600) * 1000,
  };
  return accessTokenCache.token;
}

// ---------------------------------------------------------------------------
// Firestore REST reads
// ---------------------------------------------------------------------------

function firestoreBase(projectId) {
  return `https://firestore.googleapis.com/v1/projects/${encodeURIComponent(projectId)}/databases/(default)/documents`;
}

async function firestoreGetDoc(env, projectId, accessToken, path) {
  let res;
  try {
    res = await fetch(`${firestoreBase(projectId)}/${path}`, {
      headers: { Authorization: `Bearer ${accessToken}` },
    });
  } catch {
    throw new HttpError(500, 'Firestore unreachable', 'firestore', 'firestore_unreachable');
  }
  if (res.status === 404) return null;
  if (!res.ok) {
    throw new HttpError(
      500,
      `Firestore read failed (HTTP ${res.status})`,
      'firestore',
      `firestore_read_http_${res.status}`,
    );
  }
  return parseFirestoreDocument(await res.json());
}

// All users with role == "Admin" (adminAuthorized filtered in code).
async function firestoreListAdmins(env, projectId, accessToken) {
  const res = await fetch(`${firestoreBase(projectId)}:runQuery`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${accessToken}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      structuredQuery: {
        from: [{ collectionId: 'users' }],
        where: {
          fieldFilter: {
            field: { fieldPath: 'role' },
            op: 'EQUAL',
            value: { stringValue: 'Admin' },
          },
        },
      },
    }),
  });
  if (!res.ok) {
    throw new HttpError(
      500,
      `Firestore admin query failed (HTTP ${res.status})`,
      'firestore',
      `firestore_query_http_${res.status}`,
    );
  }
  const rows = await res.json();
  const admins = [];
  for (const row of Array.isArray(rows) ? rows : []) {
    if (!row.document) continue;
    const data = parseFirestoreDocument(row.document);
    const uid = String(row.document.name || '').split('/').pop();
    admins.push({ uid, ...data });
  }
  return admins;
}

// ---------------------------------------------------------------------------
// Authorization + recipient resolution (server-side only)
// ---------------------------------------------------------------------------

function isAuthorizedAdmin(user) {
  return !!user && user.role === 'Admin' && user.adminAuthorized === true;
}

function isWorker(user) {
  // workerApproved === false explicitly blocks; a missing field is tolerated
  // so older worker docs do not silently break.
  return !!user && user.role === 'Worker' && user.workerApproved !== false;
}

function isEmptyId(v) {
  return v == null || v === '';
}

/**
 * Validates the /notify body shape. Account events carry no reportId:
 * test_notification is a self-only diagnostic push, worker_registered
 * goes to all admins, and worker_approved/worker_rejected name the
 * subject workerUid (state verified server-side). Report events must
 * name their report exactly as before, so older app versions sending
 * {event, reportId} keep working unchanged.
 */
function validateNotifyBody(body) {
  const event = body && body.event;
  if (!EVENTS.has(event)) throw new HttpError(400, 'Unknown event');
  if (event === 'test_notification' || event === 'worker_registered') {
    // Recipient is derived server-side (self / all admins); any
    // recipient fields in the body are dropped here.
    return { event, reportId: '', workerUid: '' };
  }
  if (event === 'worker_approved' || event === 'worker_rejected') {
    // workerUid only NAMES the subject account; the server verifies
    // the caller is an authorized admin and the account really is a
    // worker in the matching approved/rejected state before sending.
    const workerUid = body.workerUid;
    if (
      typeof workerUid !== 'string' ||
      workerUid.length === 0 ||
      workerUid.length > 256 ||
      workerUid.includes('/')
    ) {
      throw new HttpError(400, 'Invalid workerUid');
    }
    return { event, reportId: '', workerUid };
  }
  const reportId = body.reportId;
  if (
    typeof reportId !== 'string' ||
    reportId.length === 0 ||
    reportId.length > 256 ||
    reportId.includes('/')
  ) {
    throw new HttpError(400, 'Invalid reportId');
  }
  return { event, reportId, workerUid: '' };
}

/**
 * One-word reason for a /notify outcome, returned to the app so a
 * zero-send is diagnosable on the phone (diagnostics card) instead of
 * silent: no_recipients = recipient query resolved nobody (check
 * role == 'Admin' + adminAuthorized == true), no_token_registered =
 * recipients exist but none has a saved fcmToken, fcm_failed = FCM
 * rejected the send(s).
 */
function diagnosticReason({ recipients, sent, noToken, fcmFailed }) {
  if (sent > 0) return 'sent';
  if (!recipients) return 'no_recipients';
  if (fcmFailed > 0) return 'fcm_failed';
  if (noToken > 0) return 'no_token_registered';
  return 'not_sent';
}

/**
 * Returns { recipients, recipientUids, knownUsers, adminDiag }.
 * Each recipient is { uid, audience, push, inApp, inAppType }:
 *  - audience picks the message wording ('admin'|'citizen'|'worker'|'self')
 *  - push=false means in-app record only (citizen submit confirmation)
 *  - inApp=true means THIS worker creates the bell-list record, because
 *    the app cannot (rules: citizen/worker cannot notify admins) or to
 *    dedupe deterministically; inApp=false means the app already wrote
 *    it inside its Firestore transaction, so creating one here would
 *    duplicate it.
 * knownUsers carries already-fetched docs (admins) to save reads.
 * Throws HttpError(403) when the caller is not allowed for this event.
 */
async function authorizeAndResolveRecipients(ctx) {
  const { env, projectId, accessToken, event, report, callerUid, caller } = ctx;
  const subject = ctx.subject || null; // worker doc for account events

  const adminRecipients = async (extra = []) => {
    const allAdmins = await firestoreListAdmins(env, projectId, accessToken);
    const admins = allAdmins.filter(isAuthorizedAdmin);
    const recipients = [
      ...admins.map((a) => ({
        uid: a.uid,
        audience: 'admin',
        push: true,
        inApp: true,
        inAppType: event,
      })),
      ...extra,
    ];
    return {
      recipients,
      recipientUids: recipients.map((r) => r.uid),
      knownUsers: new Map(admins.map((a) => [a.uid, a])),
      // Diagnostic counts (no uids/tokens): separates "role query
      // found no Admin docs" from "admins exist but adminAuthorized
      // is not boolean true" from "authorized but no saved token".
      adminDiag: {
        adminDocsFound: allAdmins.length,
        adminRecipients: admins.length,
        adminsWithToken: admins.filter(
          (a) => typeof a.fcmToken === 'string' && a.fcmToken,
        ).length,
      },
    };
  };
  const only = (recipients) => ({
    recipients: recipients.filter((r) => !isEmptyId(r.uid)),
    recipientUids: recipients.filter((r) => !isEmptyId(r.uid)).map((r) => r.uid),
    knownUsers: new Map(),
  });
  const deny = () => {
    throw new HttpError(403, 'Not allowed for this event');
  };

  switch (event) {
    case 'test_notification': {
      // Self-only diagnostic: the recipient is ALWAYS the
      // authenticated caller. Any recipientUid/token in the request
      // body is ignored, and no report is involved. The caller
      // profile was already required to exist by handleNotify.
      return {
        recipients: [
          { uid: callerUid, audience: 'self', push: true, inApp: false, inAppType: event },
        ],
        recipientUids: [callerUid],
        knownUsers: new Map([[callerUid, caller]]),
      };
    }
    case 'worker_registered': {
      // Only a genuinely pending worker may announce their own
      // registration; recipients are all authorized admins.
      const status = String(caller.status || '').toLowerCase();
      if (
        caller.role !== 'Worker' ||
        caller.workerApproved === true ||
        status === 'rejected' ||
        status === 'active'
      ) {
        deny();
      }
      return adminRecipients();
    }
    case 'worker_approved':
    case 'worker_rejected': {
      if (!isAuthorizedAdmin(caller)) deny();
      if (!subject || subject.role !== 'Worker') deny();
      const status = String(subject.status || '').toLowerCase();
      if (event === 'worker_approved') {
        if (subject.workerApproved !== true) deny();
      } else if (status !== 'rejected' || subject.workerApproved === true) {
        deny();
      }
      return {
        recipients: [
          {
            uid: ctx.workerUid,
            audience: 'worker',
            push: true,
            inApp: true,
            inAppType: event,
          },
        ],
        recipientUids: [ctx.workerUid],
        knownUsers: new Map([[ctx.workerUid, subject]]),
      };
    }
    case 'new_report': {
      if (callerUid !== report.citizenId) deny();
      // Admins get push + in-app; the citizen gets an in-app
      // confirmation record only (no push to self — the success
      // screen already told them, the bell list keeps the record).
      return adminRecipients([
        {
          uid: report.citizenId,
          audience: 'citizen',
          push: false,
          inApp: true,
          inAppType: 'report_submitted',
        },
      ]);
    }
    case 'worker_assigned': {
      if (!isAuthorizedAdmin(caller)) deny();
      return only([
        // Worker's in-app record is written by the app transaction.
        {
          uid: report.assignedWorkerId,
          audience: 'worker',
          push: true,
          inApp: false,
          inAppType: event,
        },
        // Citizen learns a worker is on it (push + in-app from here).
        {
          uid: report.citizenId,
          audience: 'citizen',
          push: true,
          inApp: true,
          inAppType: event,
        },
      ]);
    }
    case 'status_changed': {
      const isAssignedWorker =
        isWorker(caller) && callerUid === report.assignedWorkerId;
      if (!isAssignedWorker && !isAuthorizedAdmin(caller)) deny();
      const citizen = {
        uid: report.citizenId,
        audience: 'citizen',
        push: true,
        // App transaction already wrote the citizen in-app record.
        inApp: false,
        inAppType: event,
      };
      // Worker Accept / Start also informs admins (push + in-app).
      // Admin-driven changes (verify) stay citizen-only, as before.
      const status = String(report.status || '').toLowerCase();
      if (isAssignedWorker && (status === 'accepted' || status === 'in progress')) {
        return adminRecipients([citizen]);
      }
      return only([citizen]);
    }
    case 'work_submitted': {
      if (!isWorker(caller) || callerUid !== report.assignedWorkerId) deny();
      return adminRecipients(); // admins only (citizen gets report_resolved)
    }
    case 'task_declined': {
      // Tradeoff: declining clears assignedWorkerId on the report, so by the
      // time this is called the caller is usually no longer the assigned
      // worker and cannot be matched against the report. We therefore allow
      // any approved Worker when the report is Verified and currently
      // unassigned (or an authorized admin). Abuse is limited: the only
      // effect is a notification to admins about a real, verified,
      // unassigned report — no data is exposed and recipients cannot be
      // chosen by the caller.
      const status = String(report.status || '').toLowerCase();
      const workerDeclineShape =
        isWorker(caller) &&
        status === 'verified' &&
        isEmptyId(report.assignedWorkerId);
      const stillAssigned =
        isWorker(caller) && callerUid === report.assignedWorkerId;
      if (!workerDeclineShape && !stillAssigned && !isAuthorizedAdmin(caller)) {
        deny();
      }
      return adminRecipients();
    }
    case 'work_sent_back': {
      // Admin returned submitted work for correction; the assigned
      // worker must hear about it (citizen already got status_changed).
      if (!isAuthorizedAdmin(caller)) deny();
      const status = String(report.status || '').toLowerCase();
      if (status !== 'in progress' || isEmptyId(report.assignedWorkerId)) {
        deny();
      }
      return only([
        {
          uid: report.assignedWorkerId,
          audience: 'worker',
          push: true,
          inApp: true,
          inAppType: event,
        },
      ]);
    }
    case 'report_resolved': {
      if (!isAuthorizedAdmin(caller)) deny();
      return only([
        // Citizen in-app record written by the app transaction.
        {
          uid: report.citizenId,
          audience: 'citizen',
          push: true,
          inApp: false,
          inAppType: event,
        },
        // Worker learns their work was approved (push + in-app here).
        {
          uid: report.assignedWorkerId,
          audience: 'worker',
          push: true,
          inApp: true,
          inAppType: event,
        },
      ]);
    }
    case 'report_rejected': {
      if (!isAuthorizedAdmin(caller)) deny();
      return only([
        {
          uid: report.citizenId,
          audience: 'citizen',
          push: true,
          inApp: false,
          inAppType: event,
        },
      ]);
    }
    default:
      deny();
  }
}

// ---------------------------------------------------------------------------
// Notification text + FCM HTTP v1 send
// ---------------------------------------------------------------------------

function notificationText(event, report, reportId, audience = 'citizen', subject = null) {
  const category = report && report.category ? ` (${report.category})` : '';
  const ref = `Report #${shortId(reportId)}${category}`;
  switch (event) {
    case 'test_notification':
      return {
        title: 'Civic Pulse test notification',
        body: 'Push notifications are working on this device.',
      };
    case 'worker_registered': {
      const name = (subject && subject.name) || 'A new worker';
      const dept =
        subject && (subject.departmentName || subject.department)
          ? ` (${subject.departmentName || subject.department})`
          : '';
      return {
        title: 'New worker registration',
        body: `${name}${dept} registered as a worker. Approval is pending.`,
      };
    }
    case 'worker_approved':
      return {
        title: 'Worker account approved',
        body: 'Your worker account has been approved by the admin. You can now access your worker dashboard.',
      };
    case 'worker_rejected':
      return {
        title: 'Registration update',
        body: 'Your worker registration was not approved by the admin. Please contact the admin office for details.',
      };
    case 'new_report':
      if (audience === 'citizen') {
        return {
          title: 'Report submitted',
          body: `${ref} was submitted successfully and is waiting for review.`,
        };
      }
      return { title: 'New civic report', body: `${ref} was just submitted and needs review.` };
    case 'worker_assigned':
      if (audience === 'citizen') {
        return {
          title: 'Worker assigned',
          body: `A worker has been assigned to ${ref}.`,
        };
      }
      return { title: 'New task assigned', body: `${ref} has been assigned to you.` };
    case 'status_changed':
      return {
        title: 'Report status updated',
        body: `${ref} is now: ${report.status || 'updated'}.`,
      };
    case 'work_submitted':
      return { title: 'Work submitted', body: `A worker submitted completed work for ${ref}.` };
    case 'task_declined':
      return { title: 'Task declined', body: `${ref} was declined and needs reassignment.` };
    case 'work_sent_back':
      return {
        title: 'Work sent back',
        body: `${ref} was sent back by the admin for correction. Please check the report and submit again.`,
      };
    case 'report_resolved':
      if (audience === 'worker') {
        return {
          title: 'Work approved',
          body: `Your work on ${ref} was approved by the admin. Thank you!`,
        };
      }
      return { title: 'Report resolved', body: `${ref} has been resolved. Thank you!` };
    case 'report_rejected':
      return { title: 'Report update', body: `${ref} was reviewed and could not be accepted.` };
    default:
      return { title: 'Civic Pulse', body: `${ref} was updated.` };
  }
}

// Deterministic in-app notification id: a retried /notify for the same
// report state reuses the id and is ignored (409), while a genuinely
// repeated event later (report updatedAt changed) gets a fresh id.
function inAppNotificationId(event, reportId, recipientUid, report) {
  const stamp = String(report.updatedAt || report.createdAt || '')
    .replace(/[^A-Za-z0-9]/g, '')
    .slice(0, 20);
  return `push_${event}_${reportId}_${recipientUid}${stamp ? `_${stamp}` : ''}`;
}

// Classify an FCM HTTP v1 error body. `stale` means the stored token is
// dead (app uninstalled / token rotated) and should be cleared so future
// sends do not keep failing against it.
function classifyFcmError(status, bodyText) {
  let code = '';
  try {
    const parsed = JSON.parse(bodyText || '{}');
    code = String(parsed?.error?.status || '');
    const details = parsed?.error?.details;
    if (Array.isArray(details)) {
      for (const d of details) {
        if (d && typeof d.errorCode === 'string') code = d.errorCode;
      }
    }
  } catch {
    /* non-JSON error body: fall through with HTTP status only */
  }
  // Only UNREGISTERED (404) proves the token itself is dead.
  // INVALID_ARGUMENT can equally mean a payload problem; clearing the
  // token for it would delete a good token on every send and make
  // pushes impossible until the next login re-saved it.
  const stale = status === 404 || code === 'UNREGISTERED';
  return { stale, code: code || `HTTP_${status}` };
}

async function sendFcm(env, projectId, accessToken, token, event, reportId, text) {
  const res = await fetch(
    `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(projectId)}/messages:send`,
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        message: {
          token,
          notification: { title: text.title, body: text.body },
          data: { event, reportId, type: event },
          android: {
            // High priority wakes a dozing/closed-app device; the
            // notification payload lets Android display it without the
            // app process running.
            priority: 'high',
            notification: {
              channel_id: 'civic_pulse_alerts',
              icon: 'launcher_icon',
              sound: 'default',
              visibility: 'PUBLIC',
            },
          },
        },
      }),
    },
  );
  if (res.ok) return { ok: true, stale: false, code: 'OK' };
  // Per-token failure: never fail the whole request, never echo the token.
  let bodyText = '';
  try {
    bodyText = await res.text();
  } catch {
    /* ignore */
  }
  const { stale, code } = classifyFcmError(res.status, bodyText);
  return { ok: false, stale, code };
}

// Remove a dead FCM token from the user doc (updateMask + empty fields
// deletes exactly those fields; exists=true avoids creating a doc).
async function clearStaleToken(projectId, accessToken, uid) {
  try {
    const params = new URLSearchParams();
    params.append('updateMask.fieldPaths', 'fcmToken');
    params.append('updateMask.fieldPaths', 'fcmTokenUpdatedAt');
    params.append('currentDocument.exists', 'true');
    await fetch(
      `${firestoreBase(projectId)}/users/${encodeURIComponent(uid)}?${params}`,
      {
        method: 'PATCH',
        headers: {
          Authorization: `Bearer ${accessToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ fields: {} }),
      },
    );
  } catch {
    /* best-effort cleanup only */
  }
}

// Create an in-app notification (bell icon) with a deterministic id.
// Create-only: if the id already exists this is a retry and Firestore
// answers 409, which is fine (returns false, nothing duplicated).
async function createInAppNotification(
  projectId,
  accessToken,
  { id, recipientUid, title, message, type, relatedReportId },
) {
  const params = new URLSearchParams();
  params.append('currentDocument.exists', 'false');
  try {
    const res = await fetch(
      `${firestoreBase(projectId)}/notifications/${encodeURIComponent(id)}?${params}`,
      {
        method: 'PATCH',
        headers: {
          Authorization: `Bearer ${accessToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          fields: {
            notificationId: { stringValue: id },
            recipientUid: { stringValue: recipientUid },
            title: { stringValue: title },
            message: { stringValue: message },
            type: { stringValue: type },
            ...(relatedReportId
              ? { relatedReportId: { stringValue: relatedReportId } }
              : {}),
            isRead: { booleanValue: false },
            createdAt: { timestampValue: new Date().toISOString() },
          },
        }),
      },
    );
    return res.ok;
  } catch {
    return false;
  }
}

// Deterministic in-app id for account events (no report): subject uid
// + recipient + subject doc stamp, so a retried approve/registration
// notify dedupes while a genuinely later decision gets a fresh id.
function accountInAppNotificationId(event, subjectUid, recipientUid, subject) {
  const stamp = String((subject && (subject.updatedAt || subject.createdAt)) || '')
    .replace(/[^A-Za-z0-9]/g, '')
    .slice(0, 20);
  return `push_${event}_${subjectUid}_${recipientUid}${stamp ? `_${stamp}` : ''}`;
}

// Best-effort marker so a pending worker's registration is announced
// to admins only once, even if the app retries the signup notify.
async function markRegistrationNotified(projectId, accessToken, uid) {
  try {
    const params = new URLSearchParams();
    params.append('updateMask.fieldPaths', 'registrationAdminNotified');
    params.append('currentDocument.exists', 'true');
    await fetch(
      `${firestoreBase(projectId)}/users/${encodeURIComponent(uid)}?${params}`,
      {
        method: 'PATCH',
        headers: {
          Authorization: `Bearer ${accessToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          fields: { registrationAdminNotified: { booleanValue: true } },
        }),
      },
    );
  } catch {
    /* best-effort only; in-app ids still dedupe */
  }
}

// ---------------------------------------------------------------------------
// City stats sync (city_stats/overview)
// Keeps the Citizen City Overview / Worker Department Overview fresh on
// every report event, instead of only when an Admin opens the dashboard.
// Aggregate counts only — no personal data. Mirror of
// lib/models/city_stats.dart (CityStats.fromReportMaps); keep in sync.
// "In Progress" counts ONLY status 'In progress' (worker tapped Start);
// Assigned/Accepted are pending, not in progress.
// ---------------------------------------------------------------------------

function normalizeReportStatus(raw) {
  const n = String(raw ?? '')
    .trim()
    .toLowerCase()
    .replaceAll('_', ' ')
    .replace(/\s+/g, ' ');
  switch (n) {
    case 'reported':
    case 'pending':
    case 'submitted':
    case 'new':
    case 'pending approval':
      return 'Reported';
    case 'verified':
      return 'Verified';
    case 'assigned':
      return 'Assigned';
    case 'accepted':
      return 'Accepted';
    case 'in progress':
    case 'inprogress':
      return 'In progress';
    case 'submitted for verification':
    case 'awaiting verification':
    case 'pending verification':
      return 'Submitted for verification';
    case 'resolved':
    case 'solved':
    case 'completed':
      return 'Resolved';
    case 'rejected':
      return 'Rejected';
    default:
      return 'Other';
  }
}

// Canonical department id (mirror of lib/models/department.dart):
// legacy ids/names/aliases collapse to one statistics key.
const DEPARTMENT_ALIASES = {
  water: 'water', water_supply: 'water', drainage: 'water',
  electricity: 'electricity', electric: 'electricity',
  street_lights: 'electricity', streetlights: 'electricity',
  sanitation: 'sanitation', garbage: 'sanitation',
  roads: 'roads', road_maintenance: 'roads',
  roads_and_infrastructure: 'roads', roads_infrastructure: 'roads',
  public_property: 'roads', gas: 'gas', public_safety: 'public_safety',
};
const CATEGORY_DEPARTMENTS = {
  'Water Supply': 'water', Water: 'water', Drainage: 'water',
  Electricity: 'electricity', 'Street Lights': 'electricity',
  Streetlights: 'electricity', Gas: 'gas', Sanitation: 'sanitation',
  Garbage: 'sanitation', 'Road Maintenance': 'roads', Roads: 'roads',
  'Roads & Infrastructure': 'roads', 'Public Property': 'roads',
  Other: 'water',
};
function canonicalDepartmentId(value) {
  const key = String(value ?? '')
    .trim().toLowerCase().replaceAll('&', ' and ')
    .replace(/[^a-z0-9]+/g, '_').replace(/_+/g, '_')
    .replace(/^_|_$/g, '');
  return DEPARTMENT_ALIASES[key] || key;
}
function reportDepartmentId(report) {
  for (const field of ['departmentId', 'department', 'departmentName']) {
    const id = canonicalDepartmentId(report[field]);
    if (id) return id;
  }
  return CATEGORY_DEPARTMENTS[String(report.category ?? '').trim()] || 'water';
}

function computeCityStats(reports, rejectedDeletedCount = 0) {
  const counts = {
    Reported: 0, Verified: 0, Assigned: 0, Accepted: 0,
    'In progress': 0, 'Submitted for verification': 0,
    Resolved: 0, Rejected: 0, Other: 0,
  };
  const categoryCounts = {};
  const departmentCounts = {};
  const dept = (key) =>
    (departmentCounts[key] ??= {
      total: 0, assigned: 0, inProgress: 0,
      submittedForVerification: 0, resolved: 0, rejected: 0, other: 0,
    });

  for (const report of reports) {
    const status = normalizeReportStatus(report.status);
    counts[status]++;
    const category = String(report.category ?? '').trim();
    if (category) categoryCounts[category] = (categoryCounts[category] || 0) + 1;
    const d = dept(reportDepartmentId(report));
    d.total++;
    if (status === 'Assigned' || status === 'Accepted') d.assigned++;
    else if (status === 'In progress') d.inProgress++;
    else if (status === 'Submitted for verification') d.submittedForVerification++;
    else if (status === 'Resolved') d.resolved++;
    else if (status === 'Rejected') d.rejected++;
    else if (status === 'Other') d.other++;
  }

  const rejectedCount = counts.Rejected + rejectedDeletedCount;
  const totalReports =
    counts.Reported + counts.Verified + counts.Assigned + counts.Accepted +
    counts['In progress'] + counts['Submitted for verification'] +
    counts.Resolved + counts.Other + rejectedCount;

  return {
    totalReports,
    reportedCount: counts.Reported,
    verifiedCount: counts.Verified,
    assignedCount: counts.Assigned,
    acceptedCount: counts.Accepted,
    inProgressCount: counts['In progress'],
    submittedForVerificationCount: counts['Submitted for verification'],
    resolvedCount: counts.Resolved,
    rejectedCount,
    rejectedDeletedCount,
    otherStatusCount: counts.Other,
    categoryCounts,
    departmentCounts,
  };
}

// Best-effort: never throws into /notify. Reads only status/category/
// department of reports (bounded), preserves rejectedDeletedCount.
async function syncCityStats(projectId, accessToken) {
  try {
    const existing = await firestoreGetDoc(
      null, projectId, accessToken, 'city_stats/overview',
    ).catch(() => null);
    const rejectedDeletedCount =
      existing && Number.isFinite(existing.rejectedDeletedCount)
        ? existing.rejectedDeletedCount
        : 0;

    const res = await fetch(`${firestoreBase(projectId)}:runQuery`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        structuredQuery: {
          from: [{ collectionId: 'reports' }],
          select: {
            fields: [
              { fieldPath: 'status' },
              { fieldPath: 'category' },
              { fieldPath: 'departmentId' },
              { fieldPath: 'department' },
              { fieldPath: 'departmentName' },
            ],
          },
          limit: 5000,
        },
      }),
    });
    if (!res.ok) {
      console.warn(`city_stats sync query failed status=${res.status}`);
      return false;
    }
    const rows = await res.json();
    const reports = [];
    for (const row of Array.isArray(rows) ? rows : []) {
      if (row.document) reports.push(parseFirestoreDocument(row.document));
    }
    const stats = computeCityStats(reports, rejectedDeletedCount);
    const write = await fetch(`${firestoreBase(projectId)}/city_stats/overview`, {
      method: 'PATCH',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        fields: toFirestoreFields({
          ...stats,
          updatedAt: new Date(),
        }),
      }),
    });
    if (!write.ok) {
      console.warn(`city_stats sync write failed status=${write.status}`);
      return false;
    }
    return true;
  } catch (error) {
    console.warn(
      `city_stats sync failed: ${error && error.message ? error.message : 'unknown'}`,
    );
    return false;
  }
}

// ---------------------------------------------------------------------------
// AI Smart Critical Detection (Phase 1) — server-side mirror of
// lib/services/critical_detection.dart. Keep constants in sync.
// Runs on every new_report: citizens cannot read each other's reports
// (Firestore rules), so clustering must happen here with the service
// account. Free tier only: one bounded query per new report.
// ---------------------------------------------------------------------------

const CRITICAL = {
  radiusMeters: 500,
  windowMs: 2 * 60 * 60 * 1000,
  recentMs: 30 * 60 * 1000,
  criticalMinReports: 4,
  criticalMinScore: 55,
  severeMinReports: 3,
  severeAvgSeverity: 9,
  severeMinScore: 60,
  criticalScoreAlone: 75,
  watchMinReports: 3,
  watchMinScore: 40,
  severity: {
    electricity: 10,
    'public safety': 10,
    gas: 9,
    'water supply': 8,
    water: 8,
    'water leakage': 8,
    drainage: 8,
    'road maintenance': 5,
    'road damage': 5,
    roads: 5,
    'street lights': 5,
    'street light': 5,
    'public property': 4,
    sanitation: 3,
    garbage: 3,
    other: 3,
  },
};

function severityFor(category) {
  return CRITICAL.severity[String(category || '').trim().toLowerCase()] ?? 3;
}

function haversineMeters(lat1, lng1, lat2, lng2) {
  const rad = (d) => (d * Math.PI) / 180;
  const dLat = rad(lat2 - lat1);
  const dLng = rad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(dLng / 2) ** 2;
  return 6371000 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function criticalDedupeKey(latitude, longitude, category, atMs) {
  const latCell = Math.round(latitude * 200);
  const lngCell = Math.round(longitude * 200);
  const bucket = Math.floor(atMs / CRITICAL.windowMs);
  const cat = String(category || '')
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_');
  return `crit_${latCell}_${lngCell}_${cat}_${bucket}`;
}

function reportCoords(report) {
  const loc = report && typeof report.location === 'object' ? report.location : {};
  const lat = Number(loc.latitude);
  const lng = Number(loc.longitude);
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) return null;
  if (lat === 0 && lng === 0) return null;
  if (Math.abs(lat) > 90 || Math.abs(lng) > 180) return null;
  return { lat, lng };
}

/// Pure cluster evaluation around the seed report. `candidates` are
/// plain report objects with reportId/category/citizenId/status/
/// createdAt(ISO)/location. Returns null without usable seed coords.
function evaluateCriticalCluster(seed, candidates, nowMs) {
  const seedCoords = reportCoords(seed);
  if (!seedCoords) return null;
  const windowStart = nowMs - CRITICAL.windowMs;
  const seen = new Set();
  const cluster = [];
  for (const r of [seed, ...candidates]) {
    const id = String(r.reportId || '');
    if (!id || seen.has(id)) continue;
    seen.add(id);
    const status = String(r.status || '').toLowerCase();
    if (status === 'resolved' || status === 'rejected') continue;
    const createdMs = Date.parse(r.createdAt || '');
    if (!Number.isFinite(createdMs) || createdMs < windowStart) continue;
    const coords = reportCoords(r);
    if (!coords) continue;
    if (
      haversineMeters(seedCoords.lat, seedCoords.lng, coords.lat, coords.lng) <=
      CRITICAL.radiusMeters
    ) {
      cluster.push({ ...r, _coords: coords, _createdMs: createdMs });
    }
  }
  if (cluster.length === 0) return null;
  cluster.sort((a, b) => a._createdMs - b._createdMs);

  const count = cluster.length;
  const reporters = new Set(
    cluster.map((r) => r.citizenId).filter((id) => id),
  );
  const distinctReporters = reporters.size || 1;
  const categoryCounts = {};
  let severitySum = 0;
  for (const r of cluster) {
    categoryCounts[r.category] = (categoryCounts[r.category] || 0) + 1;
    severitySum += severityFor(r.category);
  }
  const [dominantCategory, dominantCount] = Object.entries(
    categoryCounts,
  ).reduce((a, b) => (b[1] > a[1] ? b : a));
  const avgSeverity = severitySum / count;
  const recentCount = cluster.filter(
    (r) => r._createdMs > nowMs - CRITICAL.recentMs,
  ).length;

  // Same explainable 0-100 score as the Dart engine.
  const rawScore =
    (Math.min(count, 8) / 8) * 35 +
    (avgSeverity / 10) * 25 +
    (Math.min(distinctReporters, 6) / 6) * 20 +
    (recentCount / count) * 10 +
    (dominantCount / count) * 10;
  const riskScore = Math.round(Math.min(100, Math.max(0, rawScore)) * 10) / 10;

  const critical =
    (count >= CRITICAL.criticalMinReports &&
      riskScore >= CRITICAL.criticalMinScore) ||
    (count >= CRITICAL.severeMinReports &&
      avgSeverity >= CRITICAL.severeAvgSeverity &&
      riskScore >= CRITICAL.severeMinScore) ||
    riskScore >= CRITICAL.criticalScoreAlone;
  const level = critical
    ? 'critical'
    : count >= CRITICAL.watchMinReports ||
        (count >= 2 && riskScore >= CRITICAL.watchMinScore)
      ? 'watch'
      : 'normal';

  const centerLat =
    cluster.reduce((s, r) => s + r._coords.lat, 0) / count;
  const centerLng =
    cluster.reduce((s, r) => s + r._coords.lng, 0) / count;
  let radiusMeters = 0;
  for (const r of cluster) {
    radiusMeters = Math.max(
      radiusMeters,
      haversineMeters(centerLat, centerLng, r._coords.lat, r._coords.lng),
    );
  }
  const spanMinutes = Math.round(
    (cluster[count - 1]._createdMs - cluster[0]._createdMs) / 60000,
  );
  const explanation =
    `${count} ${dominantCategory} report${count === 1 ? '' : 's'} within ` +
    `${Math.round(radiusMeters)} m in ` +
    `${spanMinutes === 0 ? 'under a minute' : `${spanMinutes} min`}, ` +
    `reported by ${distinctReporters} citizen${distinctReporters === 1 ? '' : 's'}`;

  return {
    level,
    riskScore,
    reportIds: cluster.map((r) => String(r.reportId)),
    reportCount: count,
    distinctReporters,
    dominantCategory,
    centerLatitude: centerLat,
    centerLongitude: centerLng,
    radiusMeters: Math.round(radiusMeters),
    spanMinutes,
    explanation,
    dedupeKey: criticalDedupeKey(
      centerLat,
      centerLng,
      dominantCategory,
      nowMs,
    ),
  };
}

/// Push only on first Critical or a significant escalation, so the
/// 5th/6th report in the same zone updates the alert silently.
function shouldPushCritical(existing, result) {
  if (!existing) return true;
  if (existing.status === 'resolved') return true;
  const lastCount = Number(existing.lastPushCount || 0);
  const lastScore = Number(existing.lastPushScore || 0);
  return result.reportCount >= lastCount + 2 || result.riskScore >= lastScore + 15;
}

function toFirestoreValue(value) {
  if (value === null || value === undefined) return { nullValue: null };
  if (typeof value === 'string') return { stringValue: value };
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'number') {
    return Number.isInteger(value)
      ? { integerValue: String(value) }
      : { doubleValue: value };
  }
  if (Array.isArray(value)) {
    return { arrayValue: { values: value.map(toFirestoreValue) } };
  }
  if (value instanceof Date) return { timestampValue: value.toISOString() };
  return { stringValue: String(value) };
}

function toFirestoreFields(obj) {
  const fields = {};
  for (const [key, value] of Object.entries(obj)) {
    fields[key] = toFirestoreValue(value);
  }
  return fields;
}

async function firestoreRecentReports(projectId, accessToken, sinceMs) {
  const res = await fetch(`${firestoreBase(projectId)}:runQuery`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${accessToken}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      structuredQuery: {
        from: [{ collectionId: 'reports' }],
        where: {
          fieldFilter: {
            field: { fieldPath: 'createdAt' },
            op: 'GREATER_THAN_OR_EQUAL',
            value: { timestampValue: new Date(sinceMs).toISOString() },
          },
        },
        orderBy: [{ field: { fieldPath: 'createdAt' }, direction: 'DESCENDING' }],
        limit: 200,
      },
    }),
  });
  if (!res.ok) {
    throw new HttpError(
      500,
      `Firestore recent-reports query failed (HTTP ${res.status})`,
      'firestore',
      `firestore_query_http_${res.status}`,
    );
  }
  const rows = await res.json();
  const reports = [];
  for (const row of Array.isArray(rows) ? rows : []) {
    if (!row.document) continue;
    const data = parseFirestoreDocument(row.document);
    if (!data.reportId) {
      data.reportId = String(row.document.name || '').split('/').pop();
    }
    reports.push(data);
  }
  return reports;
}

/// Run detection for a just-created report. On Critical: upsert the
/// deduped alert, create admin in-app notifications and (on first
/// detection / escalation) push. Never throws into /notify: the
/// new_report notification must succeed even if detection fails.
async function runCriticalDetection(ctx) {
  const { projectId, accessToken, report, reportId, adminRecipients } = ctx;
  try {
    const nowMs = Date.now();
    const seed = { ...report, reportId };
    if (!reportCoords(seed)) return { level: 'normal', skipped: 'no-location' };
    const recent = await firestoreRecentReports(
      projectId,
      accessToken,
      nowMs - CRITICAL.windowMs,
    );
    const result = evaluateCriticalCluster(seed, recent, nowMs);
    if (!result || result.level !== 'critical') {
      return { level: result ? result.level : 'normal' };
    }

    const alertId = result.dedupeKey;
    const existing = await firestoreGetDoc(
      ctx.env,
      projectId,
      accessToken,
      `critical_alerts/${encodeURIComponent(alertId)}`,
    );
    const push = shouldPushCritical(existing, result);
    const nowIso = new Date(nowMs).toISOString();
    const alertDoc = {
      alertId,
      // A resolved alert in the same bucket re-opens on escalation.
      status:
        existing && existing.status === 'acknowledged' && !push
          ? 'acknowledged'
          : 'active',
      level: result.level,
      riskScore: result.riskScore,
      reportCount: result.reportCount,
      distinctReporters: result.distinctReporters,
      dominantCategory: result.dominantCategory,
      departmentId: report.departmentId || null,
      centerLatitude: result.centerLatitude,
      centerLongitude: result.centerLongitude,
      radiusMeters: result.radiusMeters,
      reportIds: result.reportIds,
      explanation: result.explanation,
      areaAddress:
        (report.location && report.location.address) || report.address || '',
      firstDetectedAt: existing?.firstDetectedAt
        ? new Date(existing.firstDetectedAt)
        : new Date(nowMs),
      lastDetectedAt: new Date(nowMs),
      lastPushAt: push
        ? new Date(nowMs)
        : existing?.lastPushAt
          ? new Date(existing.lastPushAt)
          : null,
      lastPushCount: push
        ? result.reportCount
        : Number(existing?.lastPushCount || 0),
      lastPushScore: push
        ? result.riskScore
        : Number(existing?.lastPushScore || 0),
      updatedAt: new Date(nowMs),
    };
    if (!existing) alertDoc.createdAt = new Date(nowMs);

    const upsert = await fetch(
      `${firestoreBase(projectId)}/critical_alerts/${encodeURIComponent(alertId)}`,
      {
        method: 'PATCH',
        headers: {
          Authorization: `Bearer ${accessToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ fields: toFirestoreFields(alertDoc) }),
      },
    );
    if (!upsert.ok) {
      console.warn(`critical alert upsert failed status=${upsert.status}`);
      return { level: 'critical', alertId, pushed: false };
    }

    let pushed = 0;
    if (push) {
      const text = {
        title: '🚨 Critical Zone detected',
        body: `${result.explanation}. Risk score ${Math.round(result.riskScore)}/100 — immediate attention needed.`,
      };
      for (const admin of adminRecipients) {
        // In-app notification (deterministic id per alert+count).
        const notifId = `critical_${alertId}_${admin.uid}_${result.reportCount}`;
        try {
          await fetch(
            `${firestoreBase(projectId)}/notifications/${encodeURIComponent(notifId)}?currentDocument.exists=false`,
            {
              method: 'PATCH',
              headers: {
                Authorization: `Bearer ${accessToken}`,
                'Content-Type': 'application/json',
              },
              body: JSON.stringify({
                fields: toFirestoreFields({
                  notificationId: notifId,
                  recipientUid: admin.uid,
                  title: text.title,
                  message: text.body,
                  type: 'critical_alert',
                  relatedReportId: reportId,
                  isRead: false,
                  createdAt: new Date(nowMs),
                }),
              }),
            },
          );
        } catch {
          /* in-app is best-effort; push below still runs */
        }
        if (admin.fcmToken) {
          const sent = await sendFcm(
            ctx.env,
            projectId,
            accessToken,
            admin.fcmToken,
            'critical_alert',
            reportId,
            text,
          );
          if (sent.ok) pushed++;
          else if (sent.stale) {
            await clearStaleToken(projectId, accessToken, admin.uid);
          }
        }
      }
    }
    console.log(
      `critical alert=${alertId} reports=${result.reportCount} ` +
        `score=${result.riskScore} push=${push} pushed=${pushed} at=${nowIso}`,
    );
    return {
      level: 'critical',
      alertId,
      riskScore: result.riskScore,
      reportCount: result.reportCount,
      pushed,
    };
  } catch (error) {
    console.warn(
      `critical detection failed: ${error && error.message ? error.message : 'unknown'}`,
    );
    return { level: 'normal', error: true };
  }
}

// ---------------------------------------------------------------------------
// POST /notify
// ---------------------------------------------------------------------------

async function handleNotify(request, env) {
  const projectId = env.FIREBASE_PROJECT_ID;
  if (!projectId || projectId === 'YOUR_FIREBASE_PROJECT_ID') {
    throw new HttpError(500, 'Server not configured: FIREBASE_PROJECT_ID', 'config', 'missing_project_id');
  }

  // Body size limit + JSON validation. Only {event, reportId} are read;
  // recipient/token fields from the client are ignored by design, except
  // recipientUid for report_rejected (see below).
  const raw = await request.text();
  if (raw.length > MAX_BODY_BYTES) throw new HttpError(413, 'Body too large');
  let body;
  try {
    body = JSON.parse(raw || '{}');
  } catch {
    throw new HttpError(400, 'Invalid JSON');
  }
  const { event, reportId, workerUid } = validateNotifyBody(body);
  const isTest = event === 'test_notification';
  const isAccountEvent = ACCOUNT_EVENTS.has(event);

  // Authenticate caller.
  const authHeader = request.headers.get('Authorization') || '';
  const match = authHeader.match(/^Bearer\s+(.+)$/i);
  if (!match) throw new HttpError(401, 'Missing Authorization bearer token');
  const payload = await verifyIdToken(match[1].trim(), projectId);
  const callerUid = payload.sub;

  const accessToken = await getAccessToken(env);

  let report = isAccountEvent
    ? {}
    : await firestoreGetDoc(
        env,
        projectId,
        accessToken,
        `reports/${encodeURIComponent(reportId)}`,
      );

  const caller = await firestoreGetDoc(
    env,
    projectId,
    accessToken,
    `users/${encodeURIComponent(callerUid)}`,
  );
  if (!caller) throw new HttpError(403, 'Caller profile not found');

  if (!isAccountEvent && !report) {
    // Rejected reports are deleted from Firestore, so for report_rejected
    // an authorized admin may name the citizen recipient directly. The
    // caller is still verified server-side as an authorized admin.
    const recipientUid =
      typeof body.recipientUid === 'string' ? body.recipientUid.trim() : '';
    if (
      event !== 'report_rejected' ||
      !isAuthorizedAdmin(caller) ||
      !recipientUid ||
      recipientUid.length > 256 ||
      recipientUid.includes('/')
    ) {
      throw new HttpError(404, 'Report not found');
    }
    report = { citizenId: recipientUid, status: 'Rejected' };
  }

  // Subject account for worker account events (state verified in
  // authorizeAndResolveRecipients; never trusted from the client).
  let subject = null;
  if (event === 'worker_registered') {
    subject = caller;
    if (caller.registrationAdminNotified === true) {
      // Already announced once; signup retries must not re-push admins.
      return jsonResponse(env, 200, {
        ok: true,
        event,
        recipients: 0,
        sent: 0,
        failed: 0,
        skipped: 0,
        noToken: 0,
        fcmFailed: 0,
        staleCleared: 0,
        inAppCreated: 0,
        reason: 'already_notified',
      });
    }
  } else if (event === 'worker_approved' || event === 'worker_rejected') {
    subject = await firestoreGetDoc(
      env,
      projectId,
      accessToken,
      `users/${encodeURIComponent(workerUid)}`,
    );
    if (!subject) throw new HttpError(404, 'Worker profile not found');
  }

  const { recipients, knownUsers, adminDiag } =
    await authorizeAndResolveRecipients({
      env,
      projectId,
      accessToken,
      event,
      report,
      callerUid,
      caller,
      subject,
      workerUid,
    });

  // Dedupe by uid+audience and drop empties. No self-PUSH: the caller
  // is dropped from push recipients (except test_notification, whose
  // whole purpose is a push to the caller's own device). An in-app-only
  // self record (citizen report-submitted confirmation) is kept.
  const seenRecipient = new Set();
  const uniqueRecipients = recipients.filter((r) => {
    if (isEmptyId(r.uid)) return false;
    if (r.push && r.uid === callerUid && !isTest) return false;
    const key = `${r.uid}|${r.audience}`;
    if (seenRecipient.has(key)) return false;
    seenRecipient.add(key);
    return true;
  });
  const pushRecipients = uniqueRecipients.filter((r) => r.push);

  let sent = 0;
  let noToken = 0;
  let fcmFailed = 0;
  let staleCleared = 0;
  let inAppCreated = 0;

  for (const recipient of uniqueRecipients) {
    const uid = recipient.uid;
    const text = notificationText(
      event,
      report,
      reportId,
      recipient.audience,
      subject,
    );

    // In-app notification first, so recipients see it in the bell list
    // even when they have no usable push token on any device.
    if (recipient.inApp) {
      const created = await createInAppNotification(projectId, accessToken, {
        id: isAccountEvent
          ? accountInAppNotificationId(
              event,
              event === 'worker_registered' ? callerUid : workerUid,
              uid,
              subject,
            )
          : inAppNotificationId(
              recipient.inAppType || event,
              reportId,
              uid,
              report,
            ),
        recipientUid: uid,
        title: text.title,
        message: text.body,
        type: recipient.inAppType || event,
        relatedReportId: reportId || null,
      });
      if (created) inAppCreated++;
    }

    if (!recipient.push) continue;

    let user = knownUsers.get(uid);
    if (!user) {
      user = await firestoreGetDoc(
        env,
        projectId,
        accessToken,
        `users/${encodeURIComponent(uid)}`,
      );
    }
    const token = user && typeof user.fcmToken === 'string' ? user.fcmToken : null;
    if (!token) {
      noToken++;
      continue;
    }
    const result = await sendFcm(
      env,
      projectId,
      accessToken,
      token,
      event,
      reportId,
      text,
    );
    if (result.ok) {
      sent++;
    } else {
      fcmFailed++;
      // Log the FCM error code only — never the token or recipient uid.
      console.warn(
        `notify ${event} report=${shortId(reportId)} fcm_failed code=${result.code}`,
      );
      if (result.stale) {
        await clearStaleToken(projectId, accessToken, uid);
        staleCleared++;
      }
    }
  }

  // Announce a worker registration to admins only once (see above).
  // Only mark when at least one admin recipient resolved, so a
  // registration before any admin existed can still announce later.
  if (event === 'worker_registered' && pushRecipients.length > 0) {
    await markRegistrationNotified(projectId, accessToken, callerUid);
  }

  const skipped = noToken + fcmFailed;
  const reason = diagnosticReason({
    recipients: pushRecipients.length,
    sent,
    noToken,
    fcmFailed,
  });

  // For the self-test, also resolve the admin recipient query a real
  // new_report push would use, so the phone can show whether THAT
  // path would find an admin with a token — the difference between a
  // recipient-query problem and a citizen-side/version problem.
  let diag = adminDiag || null;
  if (isTest && !diag) {
    try {
      const allAdmins = await firestoreListAdmins(env, projectId, accessToken);
      const admins = allAdmins.filter(isAuthorizedAdmin);
      diag = {
        adminDocsFound: allAdmins.length,
        adminRecipients: admins.length,
        adminsWithToken: admins.filter(
          (a) => typeof a.fcmToken === 'string' && a.fcmToken,
        ).length,
      };
    } catch {
      diag = null; // diagnostics only; the test push already ran
    }
  }

  // One summary line per request (visible in `wrangler tail` and the
  // Cloudflare dashboard). Counts only — no tokens, uids or secrets.
  console.log(
    `notify ${event} report=${shortId(reportId)} recipients=${pushRecipients.length} ` +
      `sent=${sent} noToken=${noToken} fcmFailed=${fcmFailed} ` +
      `staleCleared=${staleCleared} inApp=${inAppCreated} reason=${reason}` +
      (diag
        ? ` adminDocs=${diag.adminDocsFound} adminRecipients=${diag.adminRecipients} adminsWithToken=${diag.adminsWithToken}`
        : ''),
  );
  if (pushRecipients.length === 0) {
    console.warn(
      `notify ${event} report=${shortId(reportId)} ZERO recipients resolved ` +
        '(check users role=Admin + adminAuthorized=true, or assigned/citizen id)',
    );
  }

  // Keep City Overview counts fresh on every real report event
  // (account events do not change report counts).
  if (!isAccountEvent) {
    await syncCityStats(projectId, accessToken);
  }

  // Smart Critical Detection: every new report is checked against the
  // last 2 hours of reports. Admin recipients (with tokens) were
  // already resolved above for new_report.
  let critical = null;
  if (event === 'new_report') {
    const adminRecipients = uniqueRecipients
      .filter((r) => r.audience === 'admin')
      .map((r) => ({
        uid: r.uid,
        fcmToken: knownUsers.get(r.uid)?.fcmToken || null,
      }));
    critical = await runCriticalDetection({
      env,
      projectId,
      accessToken,
      report,
      reportId,
      adminRecipients,
    });
  }

  return jsonResponse(env, 200, {
    ok: true,
    event,
    recipients: pushRecipients.length,
    sent,
    // `failed` mirrors fcmFailed under the name the app displays.
    failed: fcmFailed,
    skipped,
    noToken,
    fcmFailed,
    staleCleared,
    inAppCreated,
    reason,
    ...(diag
      ? {
          adminDocsFound: diag.adminDocsFound,
          adminRecipients: diag.adminRecipients,
          adminsWithToken: diag.adminsWithToken,
        }
      : {}),
    ...(critical ? { critical } : {}),
  });
}

// ---------------------------------------------------------------------------
// Entry point
// ---------------------------------------------------------------------------

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    try {
      if (request.method === 'OPTIONS') {
        return new Response(null, { status: 204, headers: corsHeaders(env) });
      }
      if (url.pathname === '/health' && request.method === 'GET') {
        // Configuration booleans only (never values), so a deploy can be
        // verified from any browser: both must be true or /notify will
        // fail with HTTP 500 and no push is sent.
        return jsonResponse(env, 200, {
          ok: true,
          projectConfigured: Boolean(
            env.FIREBASE_PROJECT_ID &&
              env.FIREBASE_PROJECT_ID !== 'YOUR_FIREBASE_PROJECT_ID',
          ),
          serviceAccountConfigured: Boolean(env.FIREBASE_SERVICE_ACCOUNT_JSON),
        });
      }
      if (url.pathname === '/notify') {
        if (request.method !== 'POST') {
          return jsonResponse(env, 405, { ok: false, error: 'Method not allowed' });
        }
        return await handleNotify(request, env);
      }
      return jsonResponse(env, 404, { ok: false, error: 'Not found' });
    } catch (err) {
      const body = diagnosticErrorBody(err);
      const status = err instanceof HttpError ? err.status : 500;
      // Stage + reason only (our own strings; no secrets/tokens/uids),
      // in the response for the phone AND in `wrangler tail` logs.
      console.warn(
        `notify failed status=${status} stage=${body.stage} reason=${body.reason}`,
      );
      return jsonResponse(env, status, body);
    }
  },
};

// Exported only for local unit tests (test/helpers.test.mjs). The Worker
// runtime uses the default export above.
export const __internals = {
  base64UrlEncode,
  base64UrlDecodeToBytes,
  base64UrlDecodeJson,
  parseFirestoreValue,
  parseFirestoreFields,
  parseFirestoreDocument,
  notificationText,
  isAuthorizedAdmin,
  isWorker,
  classifyFcmError,
  inAppNotificationId,
  ACCOUNT_EVENTS,
  accountInAppNotificationId,
  EVENTS,
  validateNotifyBody,
  diagnosticReason,
  authorizeAndResolveRecipients,
  CRITICAL,
  severityFor,
  haversineMeters,
  criticalDedupeKey,
  evaluateCriticalCluster,
  shouldPushCritical,
  toFirestoreFields,
  HttpError,
  diagnosticErrorBody,
  normalizePrivateKey,
  getServiceAccount,
  getAccessToken,
  firestoreGetDoc,
  normalizeReportStatus,
  computeCityStats,
  canonicalDepartmentId,
  reportDepartmentId,
  syncCityStats,
  _resetAccessTokenCache: () => { accessTokenCache = { token: null, expiresAt: 0 }; },
};
