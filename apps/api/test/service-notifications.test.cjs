const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { setTimeout: delay } = require('node:timers/promises');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

const inbox = '/me/notifications';
async function delivered(token, expected) {
  for (let i = 0; i < 75; i++) {
    const page = await request(inbox, { token });
    if (page.items.length >= expected) return page;
    await delay(200);
  }
  assert.fail('Timed out waiting for service notifications');
}

test('service actions notify the other participant once in the shared food and service inbox', async t => {
  const [customer, provider, outsider] = await Promise.all([member(), member(), member()]);
  const put = (path, token, body) => request(path, { method: 'PUT', token, body });
  const replay = async (path, token, body) => {
    const [first, repeated] = await Promise.all([put(path, token, body), put(path, token, body)]);
    assert.deepEqual(first, repeated);
    return first;
  };
  await put('/me', customer, { displayName: 'Customer' });
  await put('/me', provider, { displayName: 'Provider' });
  const area = randomUUID(), serviceKey = randomUUID();
  const profile = { name: 'Plumber', description: 'Repair', market: 'TZ', category: 'PLUMBER', available: true,
    areas: [area], services: [{ key: serviceKey, name: 'Kitchen tap', startingPrice: '50000' }] };
  const { id: providerId } = await put('/me/services/provider', provider, profile);
  t.after(() => put('/me/services/provider', provider, { ...profile, available: false }));
  const { id } = await replay('/me/services/requests/' + randomUUID(), customer, { providerId, serviceKey, area,
    market: 'TZ', currency: 'TZS', expectedStartingPrice: '50000', title: 'Repair tap', description: 'Private job.' });
  const thread = '/me/services/conversations/' + id;
  const message = await replay(thread + '/messages/' + randomUUID(), provider, { text: 'Private message.' });

  const start = Date.now() + 5000;
  const offer = { startsAt: new Date(start + 86400000).toISOString(), timeZone: 'Africa/Dar_es_Salaam' };
  await replay(thread + '/visit-proposals/1', provider, offer);
  await replay(thread + '/visit-proposals/2', customer, { ...offer, startsAt: new Date(start).toISOString() });
  await replay(thread + '/visit-proposals/2/confirmation', provider, {});

  const kitchen = '/me/food/restaurants/' + randomUUID();
  const store = await put(kitchen, customer, { name: 'Kitchen', market: 'TZ', area, open: true, deliveryFee: '100' });
  t.after(() => request(kitchen, { method: 'DELETE', token: customer, expected: 204 }));
  const dish = await put(kitchen + '/menu/' + randomUUID(), customer, {
    name: 'Rice', section: 'Mains', description: 'Rice bowl', price: '500', available: true,
  });
  const order = await put('/me/food/orders/' + randomUUID(), provider, { restaurantId: store.id, market: 'TZ', area,
    items: [{ itemId: dish.id, quantity: 1 }], currency: 'TZS', expectedTotal: '600', deliveryAddress: 'Test address' });
  await delay(Math.max(0, start - Date.now()) + 30);
  await replay('/me/services/incoming-requests/' + id + '/completion', provider, { workSummary: 'Private summary.' });
  const review = await replay('/me/services/requests/' + id + '/review', customer, { rating: 5 });
  const [c, p] = await Promise.all([delivered(customer, 5), delivered(provider, 3)]);
  assert.deepEqual(c.items.map(n => n.type), [
    'SERVICE_COMPLETED', 'FOOD_ORDER_PLACED', 'SERVICE_VISIT_CONFIRMED', 'SERVICE_VISIT_PROPOSED', 'SERVICE_MESSAGE_RECEIVED',
  ]);
  assert.deepEqual(p.items.map(n => n.type), ['SERVICE_REVIEW_RECEIVED', 'SERVICE_VISIT_PROPOSED', 'SERVICE_REQUEST_RECEIVED']);
  assert.equal(c.items[1].orderId, order.id);
  assert.equal(c.items[4].messageId, message.id);
  assert.equal(c.items[2].revision, 2);
  assert.equal(p.items[1].revision, 2);
  assert.equal(c.items[3].revision, 1);
  assert.equal(p.items[0].reviewId, review.id);
  for (const n of [...c.items, ...p.items].filter(row => row.type.startsWith('SERVICE_'))) {
    assert.equal(n.requestId, id);
    assert.ok(Object.keys(n).every(field =>
      ['id', 'type', 'requestId', 'createdAt', 'readAt', 'messageId', 'revision', 'reviewId'].includes(field)));
  }
  assert.equal(c.unreadCount, 5);
  assert.equal(p.unreadCount, 3);
  assert.deepEqual((await request(inbox, { token: outsider })).items, []);
  const first = await request(inbox + '?limit=2', { token: customer });
  const rest = await request(inbox + '?before=' + first.nextCursor, { token: customer });
  assert.deepEqual([...first.items, ...rest.items], c.items);
  const mark = inbox + '/' + c.items[0].id + '/read';
  await request(mark, { method: 'PUT', token: provider, expected: 404 });
  await request(mark, { method: 'PUT', token: customer, expected: 204 });
  await request(mark, { method: 'PUT', token: customer, expected: 204 });
  const unread = await request(inbox + '?unread=true', { token: customer });
  assert.equal(unread.unreadCount, 4);
  assert.deepEqual(unread.items, c.items.slice(1));
});
