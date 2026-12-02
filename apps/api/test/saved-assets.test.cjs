const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

const saved = '/me/saved/assets';
const save = (id, token, expected = 204) => request(saved + '/' + id, { method: 'PUT', token, expected });
const unsave = (id, token, expected = 204) => request(saved + '/' + id, { method: 'DELETE', token, expected });
const list = (token, query = '') => request(saved + query, { token });
const status = (token, ...ids) => request(saved + '/status?ids=' + ids.join(','), { token });

test('saved listings are personal, ordered by save, and respect current publication and deletion', async t => {
  const [owner, reader, other] = await Promise.all([member(), member(), member()]);
  const pathA = '/me/assets/' + randomUUID();
  const pathB = '/me/assets/' + randomUUID();
  const listing = { market: 'TZ', area: 'Test area', category: 'ROOM', terms: 'MONTHLY_RENT', price: '300000',
    status: 'PUBLISHED', title: 'Park studio', description: 'One bedroom with a balcony.' };
  const edit = (path, changes) => request(path, { method: 'PUT', token: owner, body: { ...listing, ...changes } });
  const remove = path => request(path, { method: 'DELETE', token: owner, expected: 204 });
  t.after(() => Promise.all([remove(pathA), remove(pathB)]));
  await request('/me', { method: 'PUT', token: owner, body: { displayName: 'Owner' } });
  const a = await edit(pathA, {});
  const b = await edit(pathB, { title: 'Corner room', status: 'DRAFT' });
  await save(a.id, reader, 409);
  await Promise.all([reader, other].map(token => request('/me', { method: 'PUT', token, body: { displayName: 'Reader' } })));
  await request(saved, { expected: 401 });
  await request(saved + '/status?ids=' + a.id, { expected: 401 });
  await save(a.id, undefined, 401);
  await unsave(a.id, undefined, 401);
  await save(b.id, reader, 404);
  await edit(pathB, { title: 'Corner room' });

  await Promise.all([save(b.id, reader), save(b.id, reader)]);
  const initial = await list(reader);
  assert.equal(initial.items.length, 1);
  assert.deepEqual(initial.items[0].listing, await request('/assets/' + b.id));
  await save(a.id, reader);
  await save(b.id, reader);
  const newest = await list(reader, '?limit=1');
  assert.equal(newest.items[0].listing.id, a.id);
  const older = await list(reader, '?limit=1&before=' + newest.nextCursor);
  assert.deepEqual(older, initial);
  assert.deepEqual(await status(reader, b.id, a.id, b.id, 2147483647), { savedListingIds: [b.id, a.id] });
  for (const query of ['', '0', a.id + ',bad', Array(51).fill(a.id).join(',')]) {
    await request(saved + '/status?ids=' + query, { token: reader, expected: 400 });
  }
  assert.deepEqual(await list(other), { items: [], nextCursor: null });
  await unsave(b.id, other);
  assert.deepEqual(await status(other, b.id), { savedListingIds: [] });
  await save(b.id, other);

  await edit(pathB, { status: 'DRAFT', title: 'Draft revision' });
  assert.deepEqual(await status(reader, b.id), { savedListingIds: [] });
  assert.deepEqual((await list(reader)).items.map(row => row.listing.id), [a.id]);
  await save(b.id, reader, 404);
  await unsave(b.id, other);
  await edit(pathB, { title: 'Renovated corner room', price: '325000' });
  const restored = (await list(reader)).items[1];
  assert.equal(restored.savedAt, initial.items[0].savedAt);
  assert.deepEqual(restored.listing, await request('/assets/' + b.id));
  assert.deepEqual(await status(other, b.id), { savedListingIds: [] });

  await unsave(b.id, reader);
  await unsave(b.id, reader);
  await save(b.id, reader);
  assert.deepEqual((await list(reader)).items.map(row => row.listing.id), [b.id, a.id]);
  await save(b.id, other);
  await remove(pathB);
  assert.deepEqual(await status(reader, a.id, b.id), { savedListingIds: [a.id] });
  assert.deepEqual((await list(other)).items, []);
  await save(b.id, reader, 404);
  await unsave(b.id, reader);
});
