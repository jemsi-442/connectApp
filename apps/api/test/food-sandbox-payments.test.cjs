const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

test('sandbox payment follows the stored checkout and confirms once for its buyer', async t => {
  if (process.env.FOOD_PAYMENT_SANDBOX !== 'true') {
    await request('/me/food/orders/1/sandbox-payment', { method: 'PUT', expected: 404 });
    return;
  }
  const [buyer, seller, outsider] = await Promise.all([member(), member(), member()]);
  const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });
  for (const token of [buyer, seller]) await put('/me', token, { displayName: 'Sandbox member' });
  const path = '/me/food/restaurants/' + randomUUID();
  const location = { market: 'TZ', area: randomUUID() };
  const store = await put(path, seller, { ...location, name: 'Sandbox kitchen', deliveryFee: '125', open: true });
  t.after(() => request(path, { token: seller, method: 'DELETE', expected: 204 }));
  const dish = await put(path + '/menu/' + randomUUID(), seller,
    { name: 'Pilau', section: 'Lunch', price: '2000', available: true, description: 'Rice' });
  const basket = { ...location, items: [{ itemId: dish.id, quantity: 2 }] };
  const quote = await request('/food/restaurants/' + store.id + '/quote', { method: 'POST', body: basket });
  const checkout = { ...basket, restaurantId: store.id, currency: quote.currency, expectedTotal: quote.total,
    deliveryAddress: 'Test address' };
  const place = () => put('/me/food/orders/' + randomUUID(), buyer, checkout);
  const order = await place();
  const rejected = await place();
  const orderPath = '/me/food/orders/' + order.id;
  const payment = orderPath + '/sandbox-payment';
  await put(path + '/delivery-fee', seller, { deliveryFee: '500' }, 204);
  await request(payment, { token: buyer, expected: 404 });
  await put(payment + '/confirmation', buyer, undefined, 404);
  await put(payment, undefined, undefined, 401);
  const [pending, retry] = await Promise.all([put(payment, buyer), put(payment, buyer)]);
  assert.deepEqual(pending, retry);
  assert.equal(pending.mode, 'sandbox');
  assert.equal(pending.orderId, order.id);
  assert.equal(pending.amount, '4125');
  assert.equal(pending.currency, 'TZS');
  assert.equal(pending.status, 'PENDING');
  assert.equal(pending.confirmedAt, null);
  for (const token of [seller, outsider]) {
    await request(payment, { token, expected: 404 });
    await put(payment, token, undefined, 404);
    await put(payment + '/confirmation', token, undefined, 404);
  }
  const [confirmed, duplicate] = await Promise.all([
    put(payment + '/confirmation', buyer), put(payment + '/confirmation', buyer),
  ]);
  assert.deepEqual(confirmed, duplicate);
  assert.ok(confirmed.confirmedAt);
  assert.deepEqual(confirmed, { ...pending, status: 'CONFIRMED', confirmedAt: confirmed.confirmedAt });
  assert.deepEqual(await put(payment, buyer), confirmed);
  assert.deepEqual(await request(payment, { token: buyer }), confirmed);
  assert.equal((await request(orderPath, { token: buyer })).status, 'PLACED');
  const other = '/me/food/orders/' + rejected.id + '/sandbox-payment';
  await put(other, buyer);
  await put('/me/food/incoming-orders/' + rejected.id + '/status', seller, { status: 'REJECTED' });
  await put(other + '/confirmation', buyer, undefined, 409);
  assert.equal((await request(other, { token: buyer })).status, 'VOID');
});
