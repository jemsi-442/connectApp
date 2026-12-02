const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

test('only the merchant advances orders and tracking preserves each committed transition', async t => {
  const [merchant, buyer, outsider] = await Promise.all([member(), member(), member()]);
  const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });
  for (const token of [buyer, merchant]) await put('/me', token, { displayName: 'Tracking test member' });
  const restaurant = '/me/food/restaurants/' + randomUUID();
  const area = 'Tracking test area';
  const store = await put(restaurant, merchant, { market: 'TZ', area, open: true, name: 'Tracking kitchen', deliveryFee: '0' });
  t.after(() => request(restaurant, { method: 'DELETE', token: merchant, expected: 204 }));
  const dish = await put(restaurant + '/menu/' + randomUUID(), merchant, {
    section: 'Mains', name: 'Bowl', description: 'Rice', available: true, price: '4500',
  });
  const checkout = { market: 'TZ', area, restaurantId: store.id, deliveryAddress: 'Test street',
    items: [{ itemId: dish.id, quantity: 1 }], expectedTotal: '4500', currency: 'TZS' };
  const checkoutPath = '/me/food/orders/' + randomUUID();
  const order = await put(checkoutPath, buyer, checkout);
  await put(restaurant + '/open', merchant, { open: false }, 204);
  await put('/me/food/orders/' + randomUUID(), buyer, checkout, 404);
  assert.deepEqual(await put(checkoutPath, buyer, checkout), order);
  const own = '/me/food/orders/' + order.id;
  const incoming = '/me/food/incoming-orders/' + order.id;
  const update = (status, expected) => put(incoming + '/status', merchant, { status }, expected);
  const initial = await request(own + '/tracking', { token: buyer });
  const active = '/me/food/orders/active';
  await request(active, { expected: 401 });
  assert.deepEqual(await request(active, { token: merchant }), { items: [], nextCursor: null });
  const latestStatus = async () => (await request(active, { token: buyer })).items
    .map(row => [row.id, row.status, row.statusChangedAt]);
  assert.deepEqual(await latestStatus(), [[order.id, 'PLACED', order.createdAt]]);
  assert.deepEqual(initial, { orderId: order.id, status: 'PLACED',
    history: [{ status: 'PLACED', occurredAt: order.createdAt }] });
  assert.deepEqual(await request(incoming + '/tracking', { token: merchant }),
    { ...initial, allowedNextStatuses: ['CONFIRMED', 'REJECTED'] });
  await request(own + '/tracking', { expected: 401 });
  await put(incoming + '/status', undefined, { status: 'CONFIRMED' }, 401);
  for (const token of [buyer, outsider]) {
    await put(incoming + '/status', token, { status: 'CONFIRMED' }, 404);
    await request(incoming + '/tracking', { token, expected: 404 });
  }
  await request(own + '/tracking', { token: outsider, expected: 404 });
  await update('UNKNOWN', 400);
  await update('PLACED', 400);
  await update('OUT_FOR_DELIVERY', 409);
  const [confirmed, retry] = await Promise.all([update('CONFIRMED'), update('CONFIRMED')]);
  assert.deepEqual(confirmed, retry);
  assert.deepEqual(confirmed.allowedNextStatuses, ['PREPARING']);
  assert.deepEqual(await latestStatus(), [[order.id, 'CONFIRMED', confirmed.history.at(-1).occurredAt]]);
  await update('REJECTED', 409);
  await update('DELIVERED', 409);
  const preparing = await update('PREPARING');
  assert.deepEqual(preparing.allowedNextStatuses, ['OUT_FOR_DELIVERY']);
  assert.deepEqual(await latestStatus(), [[order.id, 'PREPARING', preparing.history.at(-1).occurredAt]]);
  await update('CONFIRMED', 409);
  const dispatched = await update('OUT_FOR_DELIVERY');
  assert.deepEqual(dispatched.allowedNextStatuses, ['DELIVERED']);
  assert.deepEqual(await latestStatus(), [[order.id, 'OUT_FOR_DELIVERY', dispatched.history.at(-1).occurredAt]]);
  const delivered = await update('DELIVERED');
  assert.deepEqual(delivered.allowedNextStatuses, []);
  assert.deepEqual(await latestStatus(), []);
  const sequence = ['PLACED', 'CONFIRMED', 'PREPARING', 'OUT_FOR_DELIVERY', 'DELIVERED'];
  assert.deepEqual(delivered.history.map(event => event.status), sequence);
  for (const event of delivered.history) assert.ok(Number.isFinite(Date.parse(event.occurredAt)));
  assert.deepEqual(await update('DELIVERED'), delivered);
  const summary = await request('/me/food/incoming-orders/summary', { token: merchant });
  assert.equal(summary.total, 1);
  assert.equal(summary.active, 0);
  assert.equal(summary.byStatus.DELIVERED, 1);
  await update('PREPARING', 409);
  const buyerTimeline = await request(own + '/tracking', { token: buyer });
  assert.deepEqual(buyerTimeline, { orderId: order.id, status: 'DELIVERED', history: delivered.history });
  assert.deepEqual(await request(incoming + '/tracking', { token: merchant }), delivered);
  assert.deepEqual(await request(own, { token: buyer }), { ...order, status: 'DELIVERED' });
  assert.deepEqual(await put(checkoutPath, buyer, checkout), { ...order, status: 'DELIVERED' });

  await put(restaurant + '/open', merchant, { open: true }, 204);
  const declined = await put('/me/food/orders/' + randomUUID(), buyer, checkout);
  const declinePath = '/me/food/incoming-orders/' + declined.id + '/status';
  const rejected = await put(declinePath, merchant, { status: 'REJECTED' });
  assert.deepEqual(rejected.history.map(event => event.status), ['PLACED', 'REJECTED']);
  assert.deepEqual(rejected.allowedNextStatuses, []);
  assert.deepEqual(await latestStatus(), []);
  assert.deepEqual(await put(declinePath, merchant, { status: 'REJECTED' }), rejected);
  await put(declinePath, merchant, { status: 'CONFIRMED' }, 409);

  const contested = await put('/me/food/orders/' + randomUUID(), buyer, checkout);
  const racePath = '/me/food/incoming-orders/' + contested.id + '/status';
  const attempts = await Promise.all(['CONFIRMED', 'REJECTED'].map(status =>
    put(racePath, merchant, { status }, [200, 409])));
  assert.equal(attempts.filter(result => result.statusCode === 409).length, 1);
  const winner = attempts.find(result => result.history);
  assert.deepEqual(winner.history.map(event => event.status), ['PLACED', winner.status]);
  assert.deepEqual(await request('/me/food/orders/' + contested.id + '/tracking', { token: buyer }),
    { orderId: contested.id, status: winner.status, history: winner.history });
  assert.deepEqual(await request('/me/food/incoming-orders/' + contested.id + '/tracking', { token: merchant }), winner);
});
