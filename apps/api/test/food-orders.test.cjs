const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

test('checkout snapshots, concurrent retries and participant receipts over HTTP', async t => {
  const [seller, buyer, another] = await Promise.all([member(), member(), member()]);
  const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });
  for (const token of [seller, another]) await put('/me', token, { displayName: 'Order test member' });

  const storePath = '/me/food/restaurants/' + randomUUID();
  const store = { name: 'Order kitchen', market: 'TZ', area: 'Test delivery area', deliveryFee: '100.55', open: true };
  const { id: restaurantId } = await put(storePath, seller, store);
  const removeStore = () => request(storePath, { method: 'DELETE', token: seller, expected: 204 });
  t.after(removeStore);
  const dishPath = storePath + '/menu/' + randomUUID();
  const dish = { name: 'Bowl', section: 'Main', description: 'A bowl', price: '1000.1234', available: true };
  const bowl = await put(dishPath, seller, dish);
  const drink = await put(storePath + '/menu/' + randomUUID(), seller, { ...dish, name: 'Drink', price: '100' });
  const items = [{ itemId: bowl.id, quantity: 2 }, { itemId: drink.id, quantity: 1 }];
  const basket = { market: 'tz', area: store.area, items };
  const quote = () => request('/food/restaurants/' + restaurantId + '/quote', { method: 'POST', body: basket });
  const quoted = await quote();
  const orders = '/me/food/orders';
  const incoming = '/me/food/incoming-orders';
  const place = orders + '/' + randomUUID();
  const checkout = { ...basket, restaurantId, deliveryAddress: '12 Test Street',
    currency: quoted.currency, expectedTotal: quoted.total };
  await put(place, undefined, checkout, 401);
  await put(place, buyer, checkout, 409);
  await put('/me', buyer, { displayName: 'Checkout buyer' });
  await put(place, buyer, { ...checkout, deliveryAddress: ' ' }, 400);
  await put(place, buyer, { ...checkout, currency: 'USD' }, 409);
  await put(place, buyer, { ...checkout, area: 'Elsewhere' }, 404);

  await put(dishPath, seller, { ...dish, price: '2000' });
  await put(place, buyer, checkout, 409);
  await put(dishPath, seller, { ...dish, available: false });
  await put(place, buyer, checkout, 409);
  assert.deepEqual((await request(orders, { token: buyer })).items, []);
  await put(dishPath, seller, dish);

  const equivalent = { ...checkout, market: 'TZ', area: store.area.toUpperCase(), items: [...items].reverse() };
  const [receipt, retry] = await Promise.all([put(place, buyer, checkout), put(place, buyer, equivalent)]);
  assert.deepEqual(receipt, retry);
  assert.equal(receipt.status, 'PLACED');
  assert.equal(receipt.restaurantName, store.name);
  assert.equal(receipt.area, store.area);
  assert.equal(receipt.total, '2200.7968');
  assert.equal(receipt.subtotal, '2100.2468');
  assert.equal(receipt.deliveryFee, '100.55');
  assert.deepEqual(receipt.items, quoted.items);
  assert.equal(receipt.deliveryAddress, checkout.deliveryAddress);
  for (const field of ['requestHash', 'buyerUid', 'merchantUid']) assert.ok(!(field in receipt));
  await put(place, buyer, { ...checkout, deliveryAddress: 'Different address' }, 409);
  const ownRead = orders + '/' + receipt.id;
  const merchantRead = incoming + '/' + receipt.id;
  await request(ownRead, { expected: 401 });
  for (const [path, token] of [[ownRead, another], [merchantRead, another], [ownRead, seller], [merchantRead, buyer]]) {
    await request(path, { token, expected: 404 });
  }

  const separate = await put(place, another, checkout);
  assert.notEqual(separate.id, receipt.id);
  const ownList = await request(orders, { token: buyer });
  assert.deepEqual(ownList.items.map(row => row.id), [receipt.id]);
  assert.equal(ownList.items[0].deliveryAddress, undefined);
  const first = await request(incoming + '?limit=1', { token: seller });
  assert.deepEqual(first.items.map(row => row.id), [separate.id]);
  const last = await request(incoming + '?limit=1&before=' + first.nextCursor, { token: seller });
  assert.deepEqual(last.items.map(row => row.id), [receipt.id]);
  assert.equal(last.nextCursor, null);

  await put(dishPath, seller, { ...dish, price: '3000', name: 'Changed dish' });
  await put(storePath, seller, { ...store, open: false, deliveryFee: '5000', name: 'Changed kitchen' });
  await put(orders + '/' + randomUUID(), buyer, checkout, 404);
  await removeStore();
  assert.deepEqual(await request(ownRead, { token: buyer }), receipt);
  assert.deepEqual(await request(merchantRead, { token: seller }), receipt);
  assert.deepEqual(await put(place, buyer, checkout), receipt);
});
