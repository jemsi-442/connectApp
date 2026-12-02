const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

const profilePath = '/me/connect/friends-profile';
const inbox = '/me/connect/conversations';
const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });

async function friend(name, area) {
  const token = await member();
  const profile = await put('/me', token, { displayName: name });
  await put(profilePath, token, { market: 'TZ', area, discoverable: true });
  return { token, ...profile };
}

function send(from, to, text, key = randomUUID(), expected = 200) {
  return put(inbox + '/' + to.memberId + '/messages/' + key, from.token, { text }, expected);
}

test('Friends inbox keeps private threads, deduplicates sends and marks only the viewed range read', async () => {
  const area = randomUUID();
  const [a, b, c] = await Promise.all(['A', 'B', 'C'].map(name => friend(name, area)));
  const bReadsA = inbox + '/' + a.memberId;
  const readThrough = id => put(bReadsA + '/read/' + id, b.token, {}, 204);
  const list = (suffix = '') => request(inbox + suffix, { token: b.token });
  await request(inbox, { expected: 401 });
  await request(bReadsA, { token: b.token, expected: 404 });
  await send(b, b, 'Self', randomUUID(), 404);
  await send(a, b, ' ', randomUUID(), 400);
  const key = randomUUID();
  const [first, retry] = await Promise.all([send(a, b, '  Hello  ', key), send(a, b, 'Hello', key)]);
  assert.deepEqual(retry, first);
  assert.deepEqual(Object.keys(first).sort(), ['createdAt','id','sentByMe','text']);
  await send(a, b, 'Changed', key, 409);
  const reply = await send(b, a, 'Hi!', key);
  assert.equal(reply.sentByMe, true);
  await request(bReadsA, { token: c.token, expected: 404 });
  await request(inbox + '/' + b.memberId, { token: c.token, expected: 404 });
  const other = await send(c, b, 'Another thread');
  const [next] = await Promise.all([send(a, b, 'Follow-up'), readThrough(first.id)]);
  const newest = await list('?limit=1');
  assert.equal(newest.items.length, 1);
  assert.deepEqual(newest.items[0], { member: { memberId: a.memberId, displayName: 'A' },
    latestMessage: { ...next, sentByMe: false }, unreadCount: 1 });
  const older = await list('?before=' + newest.nextCursor);
  assert.equal(older.items[0].member.memberId, c.memberId);
  assert.equal(older.items[0].unreadCount, 1);
  assert.equal(older.nextCursor, null);
  await put(bReadsA + '/read/' + other.id, b.token, {}, 404);
  const recent = await request(bReadsA + '?limit=2', { token: b.token });
  assert.deepEqual(recent.items.map(m => m.id), [next.id, reply.id]);
  const oldest = await request(bReadsA + '?before=' + recent.nextCursor, { token: b.token });
  assert.deepEqual(oldest.items, [{ ...first, sentByMe: false }]);
  const greeting = await request(bReadsA + '?q=HELLO', { token: b.token });
  assert.deepEqual(greeting.items, [{ ...first, sentByMe: false }]);
  const updates = await request(bReadsA + '?after=' + first.id, { token: b.token });
  assert.deepEqual(updates.items, [reply, { ...next, sentByMe: false }]);
  await request(bReadsA + '?after=0&before=1', { token: b.token, expected: 400 });
  await Promise.all([readThrough(next.id), readThrough(next.id)]);
  assert.deepEqual((await list('?unread=true')).items.map(row => row.member.memberId), [c.memberId]);
  const aInbox = await request(inbox + '?unread=true', { token: a.token });
  assert.equal(aInbox.items[0].unreadCount, 1);

  await put(profilePath, a.token, { market: 'TZ', area, discoverable: false });
  await send(b, a, 'Still there?', randomUUID(), 404);
  await send(a, b, 'Test', randomUUID(), 404);
  await put(profilePath, a.token, { market: 'TZ', area: randomUUID(), discoverable: true });
  await send(b, a, 'Wrong area', randomUUID(), 404);
  await put(profilePath, a.token, { market: 'TZ', area, discoverable: true });
  const [racing] = await Promise.all([send(a, b, 'Before block', randomUUID(), [200,404]),
    put('/me/blocks/' + a.memberId, b.token, {})]);
  await send(a, b, 'Blocked', randomUUID(), 404);
  await send(b, a, 'Blocked', randomUUID(), 404);
  assert.deepEqual(await send(a, b, 'Hello', key), first);
  await request(profilePath, { method: 'DELETE', token: b.token, expected: 204 });
  const history = await request(bReadsA + '?after=0', { token: b.token });
  assert.deepEqual(history.items.map(row => row.id), [first.id, reply.id, next.id, ...(racing.id ? [racing.id] : [])]);
});

test('Friends, asset, food and service messages share one rolling sender quota under concurrent sends', async t => {
  const area = randomUUID();
  const [provider, customer] = await Promise.all(['Provider', 'Customer'].map(name => friend(name, area)));
  const serviceKey = randomUUID();
  const catalog = { name: 'Handy', description: 'Repair', market: 'TZ', category: 'PLUMBER', available: true,
    areas: [area], services: [{ key: serviceKey, name: 'Repair', startingPrice: '40000' }] };
  const { id: providerId } = await put('/me/services/provider', provider.token, catalog);
  t.after(() => put('/me/services/provider', provider.token, { ...catalog, available: false }));
  const { id } = await put('/me/services/requests/' + randomUUID(), customer.token, { market: 'TZ', area, serviceKey, providerId,
    currency: 'TZS', expectedStartingPrice: '40000', title: 'Repair', description: 'Fix the tap.' });
  const firstKey = randomUUID();
  const first = await send(customer, provider, 'First', firstKey);
  const listingPath = '/me/assets/' + randomUUID();
  const listing = await put(listingPath, provider.token, { market: 'TZ', area, category: 'CAR', terms: 'SALE',
    status: 'PUBLISHED', title: 'Compact car', description: 'Available for viewing.', price: '6000000' });
  t.after(() => request(listingPath, { method: 'DELETE', token: provider.token, expected: 204 }));
  const inquiry = '/me/assets/listings/' + listing.id + '/messages/';
  await put(inquiry + randomUUID(), customer.token, { text: 'When can I view the car?' });
  const restaurantPath = '/me/food/restaurants/' + randomUUID();
  const restaurant = await put(restaurantPath, provider.token, { market: 'TZ', area, open: true, name: 'Kitchen', deliveryFee: '0' });
  t.after(() => request(restaurantPath, { method: 'DELETE', token: provider.token, expected: 204 }));
  const dish = await put(restaurantPath + '/menu/' + randomUUID(), provider.token, {
    section: 'Mains', name: 'Rice', description: 'Steamed rice', available: true, price: '4500',
  });
  const order = await put('/me/food/orders/' + randomUUID(), customer.token, { market: 'TZ', area, restaurantId: restaurant.id,
    deliveryAddress: 'Test street', items: [{ itemId: dish.id, quantity: 1 }], expectedTotal: '4500', currency: 'TZS' });
  const foodChat = '/me/food/conversations/' + order.id + '/messages/';
  await put(foodChat + randomUUID(), customer.token, { text: 'Ring the bell.' });
  for (let i = 0; i < 26; i++) await send(customer, provider, 'Question ' + i);
  const results = await Promise.all([send(customer, provider, 'Last slot', randomUUID(), [200,429]),
    put('/me/services/conversations/' + id + '/messages/' + randomUUID(), customer.token, { text: 'Last slot' }, [200,429])]);
  assert.equal(results.filter(result => result.id).length, 1);
  assert.equal(results.filter(result => result.statusCode === 429).length, 1);
  await put(inquiry + randomUUID(), customer.token, { text: 'Another question' }, 429);
  await put(foodChat + randomUUID(), customer.token, { text: 'Another question' }, 429);
  assert.deepEqual(await send(customer, provider, 'First', firstKey), first);
});
