const assert = require('node:assert/strict');
const { createHash, randomUUID } = require('node:crypto');
const { readFileSync } = require('node:fs');
const { setTimeout: delay } = require('node:timers/promises');
const sharp = require('sharp');
const { api, member, request } = require('./http.cjs');

async function coverDigest(listingId, coverId) {
  const response = await fetch(`${api}/api/v1/assets/${listingId}/cover/${coverId}`, { signal: AbortSignal.timeout(10000) });
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('content-type'), 'image/webp');
  const bytes = Buffer.from(await response.arrayBuffer());
  assert.equal((await sharp(bytes).metadata()).format, 'webp');
  return createHash('sha256').update(bytes).digest('hex');
}

async function upload() {
  const token = await member();
  await request('/me', { method: 'PUT', token, body: { displayName: 'Recovery fixture' } });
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
  console.log(JSON.stringify({ id, coverId, digest: await coverDigest(id, coverId) }));
}

async function verify() {
  const { id, coverId, digest } = JSON.parse(readFileSync(0, 'utf8'));
  const deadline = Date.now() + 30000;
  while (true) {
    try {
      await request('/health/ready');
      break;
    } catch (error) {
      if (Date.now() >= deadline) throw error;
      await delay(500);
    }
  }
  const listing = await request('/assets/' + id);
  assert.equal(listing.coverId, coverId);
  assert.equal(await coverDigest(id, coverId), digest);
  console.log('Restored listing serves the original WebP bytes.');
}

async function run() {
  if (process.argv[2] === 'upload') return upload();
  if (process.argv[2] === 'verify') return verify();
  throw Error('Choose upload or verify.');
}

run().catch(error => { console.error(error); process.exitCode = 1; });
