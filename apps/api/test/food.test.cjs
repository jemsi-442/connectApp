const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

test('restaurant ownership, local discovery and server-priced baskets over HTTP', async t => {
  const [owner, other] = await Promise.all([member(), member()]);
  const key = randomUUID();
  const path = '/me/food/restaurants/' + key;
  const area = 'Test ' + key;
  const restaurant = { name: 'Test kitchen', market: 'TZ', area, deliveryFee: '2500', open: true };
  const dish = { section: 'Mains', name: 'Rice bowl', description: 'Rice and vegetables',
    price: '9000.1234', available: true };
  const service = new URLSearchParams({ market: 'tz', area: area.toLowerCase() });
  const browse = '/food/restaurants?' + service;
  const write = (url, body, token = owner, expected = 200) => request(url, { method: 'PUT', token, body, expected });
  await request('/me/food/restaurants', { expected: 401 });
  await write(path, restaurant, owner, 409);
  for (const token of [owner, other]) await write('/me', { displayName: 'Food test member' }, token);
  t.after(() => request(path, { method: 'DELETE', token: owner, expected: 204 }));
  const [store, retry] = await Promise.all([write(path, restaurant), write(path, restaurant)]);
  assert.equal(store.id, retry.id);
  assert.equal(store.currency, 'TZS');
  assert.deepEqual((await request(browse)).items, []);

  const dishPath = path + '/menu/' + randomUUID();
  await write(dishPath, dish, other, 404);
  await request(path + '/menu', { token: other, expected: 404 });
  const [first, same] = await Promise.all([write(dishPath, dish), write(dishPath, dish)]);
  assert.equal(first.id, same.id);
  const second = await write(path + '/menu/' + randomUUID(), { ...dish, name: 'Juice', price: '1200' });
  const restaurantApi = '/food/restaurants/' + store.id;
  const menuPath = restaurantApi + '/menu?' + service;
  const menu = await request(menuPath + '&limit=1');
  assert.deepEqual(menu.items.map(item => item.id), [second.id]);
  assert.deepEqual((await request(menuPath + '&before=' + menu.nextCursor)).items.map(item => item.id), [first.id]);
  assert.deepEqual((await request(browse)).items.map(item => item.id), [store.id]);
  assert.deepEqual((await request('/food/restaurants?market=KE&area=' + encodeURIComponent(area))).items, []);
  assert.equal(menu.restaurant.ownerUid, undefined);
  assert.equal(menu.items[0].clientKey, undefined);

  const items = [{ itemId: first.id, quantity: 2, price: '1' }, { itemId: second.id, quantity: 1 }];
  const quote = (changes = {}, expected = 200) => request(restaurantApi + '/quote', { method: 'POST',
    body: { market: 'TZ', area, items, deliveryFee: '0', total: '1', ...changes }, expected });
  const priced = await quote();
  assert.equal(priced.subtotal, '19200.2468');
  assert.equal(priced.deliveryFee, '2500');
  assert.equal(priced.total, '21700.2468');
  assert.equal(priced.currency, 'TZS');
  assert.equal(priced.items[0].lineTotal, '18000.2468');
  await quote({ area: 'Elsewhere' }, 404);
  await quote({ market: 'KE' }, 404);
  await quote({ items: [] }, 400);
  await quote({ items: [items[0], items[0]] }, 400);
  await quote({ items: [{ itemId: first.id, quantity: 1.5 }] }, 400);
  await quote({ items: [{ itemId: 2147483647, quantity: 1 }] }, 409);

  const foreignPath = '/me/food/restaurants/' + randomUUID();
  t.after(() => request(foreignPath, { method: 'DELETE', token: other, expected: 204 }));
  await write(foreignPath, { ...restaurant, name: 'Second kitchen' }, other);
  const foreignDish = await write(foreignPath + '/menu/' + randomUUID(), dish, other);
  const missing = await quote({ items: [{ itemId: 2147483647, quantity: 2 }, { itemId: foreignDish.id, quantity: 1 }] }, 409);
  assert.deepEqual(missing.unavailableItemIds, [foreignDish.id, 2147483647]);
  assert.equal(missing.availableItemsQuote, null);

  await write(dishPath, { ...dish, price: '3200' });
  assert.equal((await quote()).total, '10100');
  await write(dishPath, { ...dish, available: false });
  await quote({}, 409);
  assert.deepEqual((await request(menuPath)).items.map(item => item.id), [second.id]);
  assert.equal((await request(path + '/menu', { token: owner })).items.length, 2);
  await write(path, { ...restaurant, open: false });
  await request(menuPath, { expected: 404 });
  await quote({}, 404);
  assert.ok(!(await request(browse)).items.some(item => item.id === store.id));
  assert.equal((await request('/me/food/restaurants', { token: owner })).items[0].open, false);
});
