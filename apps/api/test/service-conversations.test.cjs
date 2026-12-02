const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

test('service request conversations isolate participants, preserve retries and page both directions', async t => {
  const [provider, customer, stranger] = await Promise.all([member(), member(), member()]);
  const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });
  await put('/me', provider, { displayName: 'Provider' });
  await put('/me', customer, { displayName: 'Customer' });
  const option = { key: randomUUID(), name: 'Tap repair', startingPrice: '25000' };
  const profile = { name: 'Plumbing team', market: 'TZ', category: 'PLUMBER', description: 'Plumbing repairs',
    available: true, areas: ['Test ' + randomUUID()], services: [option] };
  const { id: providerId } = await put('/me/services/provider', provider, profile);
  t.after(() => put('/me/services/provider', provider, { ...profile, available: false }));
  const job = { market: 'TZ', area: profile.areas[0], serviceKey: option.key, providerId, expectedStartingPrice: '25000',
    currency: 'TZS', title: 'Leaking tap', description: 'Repair the kitchen tap.', preferredTime: 'Saturday morning' };
  const submit = () => put('/me/services/requests/' + randomUUID(), customer, job);
  const [first, second] = await Promise.all([submit(), submit()]);
  const thread = '/me/services/conversations/' + first.id;
  const other = '/me/services/conversations/' + second.id;
  const read = (query, token = customer) => request(thread + query, { token });
  const key = randomUUID();
  const send = (conversation, token, key, text, expected) => put(conversation + '/messages/' + key, token, { text }, expected);

  await request(thread, { expected: 401 });
  await request(thread, { token: stranger, expected: 404 });
  await send(thread, undefined, key, 'Hello', 401);
  await send(thread, stranger, key, 'Hello', 404);
  await send(thread, customer, key, '  ', 400);
  await send(thread, customer, key, 'a'.repeat(2001), 400);
  await send(thread, customer, 'invalid-key', 'Hello', 400);
  const empty = await read('');
  assert.deepEqual(empty.items, []);
  assert.equal(empty.request.description, job.description);
  assert.equal(empty.request.preferredTime, job.preferredTime);
  assert.equal(empty.request.id, first.id);
  assert.equal(empty.request.customerUid, undefined);
  assert.equal(empty.viewerRole, 'CUSTOMER');
  assert.equal((await read('', provider)).viewerRole, 'PROVIDER');

  const [reply, retry] = await Promise.all([send(thread, provider, key, '  Is 10 am convenient? '),
    send(thread, provider, key, 'Is 10 am convenient?')]);
  assert.deepEqual(retry, reply);
  assert.equal(reply.senderRole, 'PROVIDER');
  assert.equal(reply.text, 'Is 10 am convenient?');
  assert.deepEqual(Object.keys(reply).sort(), ['createdAt', 'id', 'senderRole', 'text']);
  await send(thread, provider, key, 'Different text', 409);
  const confirmation = await send(thread, customer, key, 'Yes, thank you!');
  assert.equal(confirmation.senderRole, 'CUSTOMER');
  const newest = await read('?limit=1');
  assert.deepEqual(newest.items, [confirmation]);
  const older = await read('?limit=1&before=' + newest.nextCursor);
  assert.deepEqual(older.items, [reply]);
  assert.equal(older.nextCursor, null);
  const initial = await read('?after=0&limit=1');
  assert.deepEqual(initial.items, [reply]);
  assert.deepEqual((await read('?after=' + initial.nextCursor)).items, [confirmation]);
  assert.deepEqual((await read('?after=' + confirmation.id)).items, []);
  await request(thread + '?after=0&before=1', { token: customer, expected: 400 });
  await request(thread + '?after=-1', { token: customer, expected: 400 });
  assert.deepEqual((await request(other, { token: provider })).items, []);

  // A paused provider can still discuss an existing request.
  await put('/me/services/provider', provider, { ...profile, available: false });
  for (let i = 0; i < 28; i++) await send(other, customer, randomUUID(), 'Follow-up ' + i);
  const lastSlot = await Promise.all([thread, other].map(conversation =>
    send(conversation, customer, randomUUID(), 'One more question', [200, 429])));
  assert.equal(lastSlot.filter(result => result.senderRole === 'CUSTOMER').length, 1);
  assert.equal(lastSlot.filter(result => result.statusCode === 429).length, 1);
  assert.deepEqual(await send(thread, customer, key, confirmation.text), confirmation);
  const latest = await send(thread, provider, randomUUID(), 'See you then.');
  const updates = await read('?after=' + confirmation.id);
  assert.equal(updates.items.at(-1).id, latest.id);
});
