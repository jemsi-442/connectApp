const assert = require('node:assert/strict');
const { createHash, randomUUID } = require('node:crypto');
const { readFileSync, writeFileSync } = require('node:fs');
const { setTimeout: delay } = require('node:timers/promises');
const sharp = require('sharp');
const { api, emulator, request } = require('./http.cjs');

async function coverDigest(listingId, coverId) {
  const response = await fetch(`${api}/api/v1/assets/${listingId}/cover/${coverId}`, { signal: AbortSignal.timeout(10000) });
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('content-type'), 'image/webp');
  const bytes = Buffer.from(await response.arrayBuffer());
  assert.equal((await sharp(bytes).metadata()).format, 'webp');
  return createHash('sha256').update(bytes).digest('hex');
}

async function authenticate(action, email, password) {
  const response = await fetch(`${emulator}/identitytoolkit.googleapis.com/v1/accounts:${action}?key=demo-key`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, signal: AbortSignal.timeout(10000),
    body: JSON.stringify({ email, password, returnSecureToken: true }),
  });
  assert.equal(response.status, 200, `Emulator ${action} returned ${response.status}`);
  return response.json();
}

async function upload(fixturePath) {
  const email = `recovery-${randomUUID()}@example.test`;
  const password = randomUUID();
  const { localId, idToken: token } = await authenticate('signUp', email, password);
  const { memberId } = await request('/me', { method: 'PUT', token, body: { displayName: 'Recovery fixture' } });
  const body = new FormData();
  const fields = { market: 'TZ', area: 'Test area', category: 'ROOM', terms: 'MONTHLY_RENT',
    title: 'Recovery fixture', description: 'Room with a balcony.', price: '300000', status: 'PUBLISHED' };
  for (const [key, value] of Object.entries(fields)) body.set(key, value);
  const png = await sharp({ create: { width: 8, height: 6, channels: 3, background: '#07655c' } }).png().toBuffer();
  body.set('cover', new Blob([png], { type: 'image/png' }), 'room.png');
  const response = await fetch(`${api}/api/v1/me/assets/${randomUUID()}`, {
    method: 'PUT', headers: { Authorization: `Bearer ${token}` }, body, signal: AbortSignal.timeout(10000),
  });
  assert.equal(response.status, 200);
  const { id, coverId } = await response.json();
  assert.ok(coverId);
  assert.ok(localId && memberId);
  writeFileSync(fixturePath, JSON.stringify({ email, password, localId, memberId, id, coverId,
    digest: await coverDigest(id, coverId) }), { flag: 'wx', mode: 0o600 });
}

async function verify() {
  const { email, password, localId, memberId, id, coverId, digest } = JSON.parse(readFileSync(0, 'utf8'));
  const deadline = Date.now() + 45000;
  let signedIn;
  while (true) {
    try {
      await request('/health/ready');
      signedIn = await authenticate('signInWithPassword', email, password);
      break;
    } catch (error) {
      if (Date.now() >= deadline) throw error;
      await delay(500);
    }
  }
  assert.equal(signedIn.localId, localId);
  const token = signedIn.idToken;
  const owned = await request('/me/assets', { token });
  assert.ok(owned.items.some(item => item.id === id && item.coverId === coverId));
  const profile = await request('/me', { method: 'PUT', token, body: {} });
  assert.equal(profile.memberId, memberId);
  console.log('Fresh sign-in recovered the original Firebase UID, member profile and owned listing.');
  const listing = await request('/assets/' + id);
  assert.equal(listing.coverId, coverId);
  assert.equal(await coverDigest(id, coverId), digest);
  console.log('Restored listing serves the original WebP bytes.');
}

async function run() {
  if (process.argv[2] === 'upload' && process.argv[3]) return upload(process.argv[3]);
  if (process.argv[2] === 'verify') return verify();
  throw Error('Choose upload FIXTURE_PATH or verify.');
}

run().catch(error => { console.error(error); process.exitCode = 1; });
