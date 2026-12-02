const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { initializeApp, deleteApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { member, request, emulator: emulatorOrigin } = require('./http.cjs');

const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });
const remove = (memberId, token) => request('/me/blocks/' + memberId, { method: 'DELETE', token, expected: 204 });

// Create a moderator in the development emulator through its administrative SDK.
async function moderator() {
  const emulator = new URL(emulatorOrigin);
  process.env.FIREBASE_AUTH_EMULATOR_HOST = emulator.host;
  const projectId = process.env.FIREBASE_PROJECT_ID || 'demo-jaytrix-connect';
  const app = initializeApp({ projectId }, randomUUID());
  try {
    const auth = getAuth(app);
    const email = randomUUID() + '@example.test', password = randomUUID();
    const user = await auth.createUser({ email, password });
    await auth.setCustomUserClaims(user.uid, { moderator: true });
    const res = await fetch(new URL('/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-key', emulator), {
      method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ email, password, returnSecureToken: true }),
      signal: AbortSignal.timeout(10000),
    });
    assert.equal(res.status, 200);
    return (await res.json()).idToken;
  } finally {
    await deleteApp(app);
  }
}

test('private profile reports, optional blocks, rate limit and an audited moderator decision', async () => {
  const [reporter, target, reviewer] = await Promise.all([member(), moderator(), moderator()]);
  const owner = await put('/me', reporter, { displayName: 'Reporter', moderator: true });
  const profile = await put('/me', target, { displayName: 'Reported member' });
  const key = '/me/reports/' + randomUUID();
  const body = { memberId: profile.memberId, reason: 'HARASSMENT', details: 'Unwanted messages.', blockAlso: true };
  await put(key, undefined, body, 401);
  await put(key, reporter, { ...body, reason: 'INVALID' }, 400);
  await put(key, reporter, { ...body, memberId: owner.memberId }, 400);
  await put(key, reporter, { ...body, memberId: randomUUID() }, 404);
  const [receipt, repeat] = await Promise.all([put(key, reporter, body), put(key, reporter, body)]);
  assert.deepEqual(receipt, repeat);
  assert.deepEqual(Object.keys(receipt).sort(), ['createdAt', 'id']);
  const blocks = () => request('/me/blocks', { token: reporter });
  assert.deepEqual((await blocks()).items[0].target, profile);
  assert.deepEqual((await request('/me/blocks', { token: target })).items, []);
  await remove(profile.memberId, reporter);
  assert.deepEqual(await put(key, reporter, body), receipt);
  assert.deepEqual((await blocks()).items, []);
  await put(key, reporter, { ...body, reason: 'SCAM' }, 409);

  const mod = '/moderation/reports';
  const item = mod + '/' + receipt.id;
  await request(mod, { expected: 401 });
  await request(item, { token: reporter, expected: 403 });
  await request(item, { token: target, expected: 404 });
  assert.ok(!(await request(mod, { token: target })).items.some(row => row.id === receipt.id));
  const record = await request(item, { token: reviewer });
  assert.equal(record.reason, body.reason);
  assert.equal(record.details, body.details);
  assert.equal(record.status, 'OPEN');
  assert.deepEqual(record.reporter, owner);
  const decision = { status: 'RESOLVED', note: 'Reviewed the report.' };
  await put(item + '/decision', target, decision, 404);
  const [closed, retry] = await Promise.all([put(item + '/decision', reviewer, decision), put(item + '/decision', reviewer, decision)]);
  assert.deepEqual(closed, retry);
  assert.equal(closed.status, 'RESOLVED');
  assert.ok(closed.reviewedAt);
  await put(item + '/decision', reviewer, { ...decision, status: 'DISMISSED' }, 409);
  assert.ok((await request(mod + '?status=RESOLVED', { token: reviewer })).items.some(row => row.id === receipt.id));

  const reportOnly = { memberId: profile.memberId, reason: 'SCAM' };
  for (let i = 0; i < 3; i++) await put('/me/reports/' + randomUUID(), reporter, reportOnly);
  const last = await Promise.all([1, 2].map(() => put('/me/reports/' + randomUUID(), reporter, reportOnly, [200, 429])));
  assert.equal(last.filter(row => row.id).length, 1);
  assert.equal(last.filter(row => row.statusCode === 429).length, 1);
  await put('/me/reports/' + randomUUID(), reporter, body, 429);
  assert.deepEqual((await blocks()).items, []);
  assert.deepEqual(await put(key, reporter, body), receipt);
});

test('either side can prevent new contact while prior receipts and committed retries stay accessible', async t => {
  const [provider, customer] = await Promise.all([member(), member()]);
  const p = await put('/me', provider, { displayName: 'Provider' });
  const c = await put('/me', customer, { displayName: 'Customer' });
  const area = randomUUID(), serviceKey = randomUUID();
  const profile = { name: 'Plumber', description: 'Repair', market: 'TZ', category: 'PLUMBER', available: true,
    areas: [area], services: [{ key: serviceKey, name: 'Kitchen tap', startingPrice: '50000' }] };
  const { id: providerId } = await put('/me/services/provider', provider, profile);
  t.after(() => put('/me/services/provider', provider, { ...profile, available: false }));
  const job = { providerId, serviceKey, area, market: 'TZ', currency: 'TZS', expectedStartingPrice: '50000',
    title: 'Tap', description: 'Repair the tap.' };
  const jobs = '/me/services/requests/';
  const original = jobs + randomUUID();
  const receipt = await put(original, customer, job);
  const thread = '/me/services/conversations/' + receipt.id;
  assert.equal((await request(thread, { token: provider })).otherMemberId, c.memberId);
  assert.equal((await request(thread, { token: customer })).otherMemberId, p.memberId);
  const messages = thread + '/messages/';
  const saved = messages + randomUUID(), message = { text: 'When can you visit?' };
  const old = await put(saved, customer, message);
  const kitchen = '/me/food/restaurants/' + randomUUID();
  const store = await put(kitchen, provider, { name: 'Test kitchen', area, market: 'TZ', open: true, deliveryFee: '100' });
  t.after(() => request(kitchen, { method: 'DELETE', token: provider, expected: 204 }));
  const dish = await put(kitchen + '/menu/' + randomUUID(), provider, {
    name: 'Rice', section: 'Mains', description: 'Rice bowl', price: '500', available: true,
  });
  const orderPath = '/me/food/orders/' + randomUUID();
  const order = { restaurantId: store.id, area, market: 'TZ', deliveryAddress: 'Front entrance',
    items: [{ itemId: dish.id, quantity: 1 }], currency: 'TZS', expectedTotal: '600' };
  const existing = await put(orderPath, customer, order);

  await Promise.all([put('/me/blocks/' + p.memberId, customer, {}), put('/me/blocks/' + c.memberId, provider, {})]);
  await remove(p.memberId, customer);
  await put(jobs + randomUUID(), customer, job, 403);
  await put('/me/food/orders/' + randomUUID(), customer, order, 403);
  assert.deepEqual(await put(orderPath, customer, order), existing);
  await put(messages + randomUUID(), customer, message, 403);
  await put(messages + randomUUID(), provider, message, 403);
  await put(thread + '/visit-proposals/1', provider, { startsAt: new Date(Date.now() + 86400000).toISOString(), timeZone: 'UTC' }, 403);
  const history = await request(thread, { token: customer });
  assert.deepEqual(history.items, [old]);
  assert.deepEqual(history.request.visitProposals, []);
  assert.deepEqual(await put(original, customer, job), receipt);
  assert.deepEqual(await put(saved, customer, message), old);
  await remove(c.memberId, provider);
  await put(messages + randomUUID(), provider, { text: 'Tomorrow.' });
});
