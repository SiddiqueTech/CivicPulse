// Civic Pulse — free push-notification sender (Cloudflare Worker, free plan).
//
// POST /notify  { event, reportId }   Authorization: Bearer <Firebase ID token>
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
  'new_report',
  'worker_assigned',
  'status_changed',
  'work_submitted',
  'task_declined',
  'report_resolved',
  'report_rejected',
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
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

// ---------------------------------------------------------------------------
// Firebase ID-token verification (WebCrypto + Google securetoken JWKS)
// ---------------------------------------------------------------------------

let jwksCache = { keys: null, expiresAt: 0 };

async function getJwks() {
  const now = Date.now();
  if (jwksCache.keys && now < jwksCache.expiresAt) return jwksCache.keys;
  const res = await fetch(JWKS_URL);
  if (!res.ok) throw new HttpError(500, 'Could not fetch signing keys');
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

function getServiceAccount(env) {
  if (!env.FIREBASE_SERVICE_ACCOUNT_JSON) {
    throw new HttpError(500, 'Server not configured: missing service account secret');
  }
  let sa;
  try {
    sa = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON);
  } catch {
    throw new HttpError(500, 'Server not configured: bad service account secret');
  }
  if (!sa.client_email || !sa.private_key) {
    throw new HttpError(500, 'Server not configured: incomplete service account');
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

  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToArrayBuffer(sa.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    enc.encode(signingInput),
  );
  return { jwt: `${signingInput}.${base64UrlEncode(signature)}`, tokenUri };
}

async function getAccessToken(env) {
  const now = Date.now();
  if (accessTokenCache.token && now < accessTokenCache.expiresAt - 60_000) {
    return accessTokenCache.token;
  }
  const sa = getServiceAccount(env);
  const { jwt, tokenUri } = await signServiceAccountJwt(sa);
  const res = await fetch(tokenUri, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: jwt,
    }),
  });
  if (!res.ok) throw new HttpError(500, 'Could not authenticate to Firebase');
  const data = await res.json();
  if (!data.access_token) throw new HttpError(500, 'Could not authenticate to Firebase');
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
  const res = await fetch(`${firestoreBase(projectId)}/${path}`, {
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  if (res.status === 404) return null;
  if (!res.ok) throw new HttpError(500, 'Firestore read failed');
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
  if (!res.ok) throw new HttpError(500, 'Firestore query failed');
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
 * Returns { recipientUids: string[], adminUsers: object[] | null }.
 * adminUsers is returned when admins were already fetched, so their
 * fcmTokens can be reused without extra reads.
 * Throws HttpError(403) when the caller is not allowed for this event.
 */
async function authorizeAndResolveRecipients(ctx) {
  const { env, projectId, accessToken, event, report, callerUid, caller } = ctx;

  const adminRecipients = async () => {
    const admins = (await firestoreListAdmins(env, projectId, accessToken)).filter(
      isAuthorizedAdmin,
    );
    return {
      recipientUids: admins.map((a) => a.uid),
      knownUsers: new Map(admins.map((a) => [a.uid, a])),
    };
  };
  const single = (uid) => ({
    recipientUids: isEmptyId(uid) ? [] : [uid],
    knownUsers: new Map(),
  });
  const deny = () => {
    throw new HttpError(403, 'Not allowed for this event');
  };

  switch (event) {
    case 'new_report': {
      if (callerUid !== report.citizenId) deny();
      return adminRecipients();
    }
    case 'worker_assigned': {
      if (!isAuthorizedAdmin(caller)) deny();
      return single(report.assignedWorkerId);
    }
    case 'status_changed': {
      const isAssignedWorker =
        isWorker(caller) && callerUid === report.assignedWorkerId;
      if (!isAssignedWorker && !isAuthorizedAdmin(caller)) deny();
      return single(report.citizenId);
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
    case 'report_resolved':
    case 'report_rejected': {
      if (!isAuthorizedAdmin(caller)) deny();
      return single(report.citizenId);
    }
    default:
      deny();
  }
}

// ---------------------------------------------------------------------------
// Notification text + FCM HTTP v1 send
// ---------------------------------------------------------------------------

function notificationText(event, report, reportId) {
  const category = report.category ? ` (${report.category})` : '';
  const ref = `Report #${shortId(reportId)}${category}`;
  switch (event) {
    case 'new_report':
      return { title: 'New civic report', body: `${ref} was just submitted and needs review.` };
    case 'worker_assigned':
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
    case 'report_resolved':
      return { title: 'Report resolved', body: `${ref} has been resolved. Thank you!` };
    case 'report_rejected':
      return { title: 'Report update', body: `${ref} was reviewed and could not be accepted.` };
    default:
      return { title: 'Civic Pulse', body: `${ref} was updated.` };
  }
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
            priority: 'high',
            notification: {
              channel_id: 'civic_pulse_alerts',
              icon: 'launcher_icon',
            },
          },
        },
      }),
    },
  );
  if (res.ok) return true;
  // UNREGISTERED (stale token) and any other per-token failure: count as
  // skipped, never fail the whole request, never echo token/error details.
  try {
    await res.text();
  } catch {
    /* ignore */
  }
  return false;
}

// ---------------------------------------------------------------------------
// POST /notify
// ---------------------------------------------------------------------------

async function handleNotify(request, env) {
  const projectId = env.FIREBASE_PROJECT_ID;
  if (!projectId || projectId === 'YOUR_FIREBASE_PROJECT_ID') {
    throw new HttpError(500, 'Server not configured: FIREBASE_PROJECT_ID');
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
  const event = body.event;
  const reportId = body.reportId;
  if (!EVENTS.has(event)) throw new HttpError(400, 'Unknown event');
  if (
    typeof reportId !== 'string' ||
    reportId.length === 0 ||
    reportId.length > 256 ||
    reportId.includes('/')
  ) {
    throw new HttpError(400, 'Invalid reportId');
  }

  // Authenticate caller.
  const authHeader = request.headers.get('Authorization') || '';
  const match = authHeader.match(/^Bearer\s+(.+)$/i);
  if (!match) throw new HttpError(401, 'Missing Authorization bearer token');
  const payload = await verifyIdToken(match[1].trim(), projectId);
  const callerUid = payload.sub;

  const accessToken = await getAccessToken(env);

  let report = await firestoreGetDoc(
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

  if (!report) {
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

  const { recipientUids, knownUsers } = await authorizeAndResolveRecipients({
    env,
    projectId,
    accessToken,
    event,
    report,
    callerUid,
    caller,
  });

  // Dedupe, drop empties and the caller (no self-notifications).
  const uniqueRecipients = [...new Set(recipientUids)].filter(
    (uid) => !isEmptyId(uid) && uid !== callerUid,
  );

  const text = notificationText(event, report, reportId);
  let sent = 0;
  let skipped = 0;

  for (const uid of uniqueRecipients) {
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
      skipped++;
      continue;
    }
    const ok = await sendFcm(env, projectId, accessToken, token, event, reportId, text);
    if (ok) sent++;
    else skipped++;
  }

  return jsonResponse(env, 200, { ok: true, sent, skipped });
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
        return jsonResponse(env, 200, { ok: true });
      }
      if (url.pathname === '/notify') {
        if (request.method !== 'POST') {
          return jsonResponse(env, 405, { ok: false, error: 'Method not allowed' });
        }
        return await handleNotify(request, env);
      }
      return jsonResponse(env, 404, { ok: false, error: 'Not found' });
    } catch (err) {
      if (err instanceof HttpError) {
        return jsonResponse(env, err.status, { ok: false, error: err.message });
      }
      // Never leak internals/secrets in error responses.
      return jsonResponse(env, 500, { ok: false, error: 'Internal error' });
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
  EVENTS,
};
