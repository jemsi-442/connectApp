const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

const own = '/me/connect/friends-profile';
const people = '/connect/friends';
const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });
const remove = (path, token) => request(path, { method: 'DELETE', token, expected: 204 });

test('Friends discovery requires mutual visibility and enforces area and blocks on cards and direct reads', async t => {
  const [viewer, jordan, sam, legacy] = await Promise.all([member(), member(), member(), member()]);
  const area = 'Area ' + randomUUID();
  const basic = { market: 'TZ', area, discoverable: true };
  await request(people, { expected: 401 });
  await request(own, { expected: 401 });
  await put(own, viewer, basic, 409);
  const profiles = [];
  for (const [token, name] of [[viewer, 'Viewer'], [jordan, 'Jordan'], [sam, 'Sam'], [legacy, 'Existing member']]) {
    profiles.push(await put('/me', token, { displayName: name }));
  }
  t.after(() => Promise.all([viewer, jordan, sam].map(token => remove(own, token))));
  const [me, j, s, l] = profiles;
  const jordanPath = people + '/' + j.memberId;
  const browse = () => request(people, { token: viewer });
  await request(own, { token: legacy, expected: 404 });
  await request(people, { token: legacy, expected: 403 });
  const today = new Date();
  const birthDate = (today.getUTCFullYear() - 28) + '-01-01';
  const details = { ...basic, area: area.toUpperCase(), occupation: 'Designer', about: 'I enjoy local projects.',
    birthDate, interests: ['Design', 'Travel'], skills: ['Research'] };
  const [saved, retry] = await Promise.all([put(own, jordan, details), put(own, jordan, details)]);
  assert.deepEqual(retry, saved);
  assert.equal(saved.birthDate, birthDate);
  await request(jordanPath, { token: legacy, expected: 403 });
  await put(own, viewer, { ...basic, discoverable: false });
  await request(people, { token: viewer, expected: 403 });
  const samDetails = { ...basic, interests: ['Design'] };
  await put(own, sam, samDetails);
  await put(own, viewer, basic);
  const first = await request(people + '?interest=DESIGN&limit=1', { token: viewer });
  assert.deepEqual(first.items.map(row => row.memberId), [s.memberId]);
  assert.equal(first.items[0].age, null);
  const next = await request(people + '?interest=design&limit=1&before=' + first.nextCursor, { token: viewer });
  assert.equal(next.nextCursor, null);
  assert.deepEqual(next.items, [{ memberId: j.memberId, displayName: 'Jordan', marketCode: 'TZ',
    area: details.area, occupation: 'Designer', interests: details.interests, age: 28 }]);
  const jordanDetail = await request(jordanPath, { token: viewer });
  assert.deepEqual(jordanDetail, { ...next.items[0], about: details.about, skills: ['Research'] });
  await request(people + '/' + me.memberId, { token: viewer, expected: 404 });
  await request(people + '/' + l.memberId, { token: viewer, expected: 404 });
  await put(own, jordan, { ...details, interests: ['Food'], birthDate: null });
  assert.deepEqual((await request(people + '?interest=travel', { token: viewer })).items, []);
  assert.equal((await request(jordanPath, { token: viewer })).age, null);

  await Promise.all([put('/me/blocks/' + j.memberId, viewer, {}), put('/me/blocks/' + me.memberId, jordan, {})]);
  const checkBlocked = async () => {
    assert.deepEqual((await browse()).items.map(row => row.memberId), [s.memberId]);
    await request(jordanPath, { token: viewer, expected: 404 });
    await request(people + '/' + me.memberId, { token: jordan, expected: 404 });
  };
  await checkBlocked();
  await remove('/me/blocks/' + j.memberId, viewer);
  await checkBlocked();
  await remove('/me/blocks/' + me.memberId, jordan);
  await request(jordanPath, { token: viewer });
  await put(own, jordan, { ...details, area: area + ' West' });
  await request(jordanPath, { token: viewer, expected: 404 });
  assert.deepEqual((await browse()).items.map(row => row.memberId), [s.memberId]);
  await put(own, jordan, { ...details, discoverable: false });
  await request(jordanPath, { token: viewer, expected: 404 });
  await request(people, { token: jordan, expected: 403 });
  assert.deepEqual((await browse()).items.map(row => row.memberId), [s.memberId]);
  await remove(own, sam);
  await remove(own, sam);
  await request(people + '/' + s.memberId, { token: viewer, expected: 404 });
  assert.deepEqual(await browse(), { items: [], nextCursor: null });
  assert.deepEqual(await put('/me', sam, {}), s);
});

test('invalid Friends edits leave the saved profile intact', async t => {
  const token = await member();
  await put('/me', token, { displayName: 'Draft owner' });
  const draft = { market: 'tz', area: 'Named area', discoverable: false, interests: ['Music'] };
  const saved = await put(own, token, draft);
  t.after(() => remove(own, token));
  for (const change of [{ interests: ['Music', ' music '] }, { skills: Array(13).fill('Skill') }, { area: '' },
    { discoverable: 'true' }, { market: 'ZZ' }, { birthDate: '2025-02-29' }, { birthDate: '9999-01-01' }]) {
    await put(own, token, { ...draft, ...change }, 400);
  }
  assert.deepEqual(await request(own, { token }), saved);
});
