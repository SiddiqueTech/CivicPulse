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

test('event allowlist is exactly the 7 supported events', () => {
  assert.equal(EVENTS.size, 7);
  assert.equal(EVENTS.has('new_report'), true);
  assert.equal(EVENTS.has('anything_else'), false);
});
