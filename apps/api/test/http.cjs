const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');

const api = process.env.TEST_API_ORIGIN || `http://127.0.0.1:${process.env.PORT || 3000}`;
const emulator = process.env.TEST_AUTH_EMULATOR_ORIGIN || `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST || '127.0.0.1:9099'}`;

async function request(path, { method = 'GET', token, body, expected = 200 } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body) headers['Content-Type'] = 'application/json';
  const response = await fetch(`${api}/api/v1${path}`, {
    method, headers, body: body && JSON.stringify(body), signal: AbortSignal.timeout(10000),
  });
  const allowed = Array.isArray(expected) ? expected : [expected];
  assert.ok(allowed.includes(response.status), `${method} ${path} returned ${response.status}`);
  if (response.status !== 204) return response.json();
}

async function member() {
  const response = await fetch(`${emulator}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-key`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, signal: AbortSignal.timeout(10000),
    body: JSON.stringify({
      email: `api-${randomUUID()}@example.test`, password: randomUUID(), returnSecureToken: true,
    }),
  });
  assert.equal(response.status, 200, 'The development Auth Emulator must accept new accounts.');
  const { idToken } = await response.json();
  assert.ok(idToken);
  return idToken;
}

module.exports = { request, member, emulator, api };
