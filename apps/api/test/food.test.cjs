const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

test('cheapest-first menu pages preserve search, budget and equal-price ties', async t => {
  const token = await member();
  const area = randomUUID();
  const path = '/me/food/restaurants/' + randomUUID();
  const write = (url, body) => request(url, { method: 'PUT', token, body });
  await write('/me', { displayName: 'Menu owner' });
  const store = await write(path, { name: 'Lunch shop', market: 'TZ', area, deliveryFee: '0', open: true });
  t.after(() => request(path, { method: 'DELETE', token, expected: 204 }));
  const dish = (name, price, available = true) => ({ name, price, available, section: 'Lunch', description: name });
  const add = body => write(path + '/menu/' + randomUUID(), body);
  const dearer = await add(dish('Rice and beans', '3200.1235'));
  const firstPath = path + '/menu/' + randomUUID();
  const first = await write(firstPath, dish('Plain rice', '3200.1234'));
  const tied = await add(dish('Coconut rice', '3200.1234'));
  await add(dish('Rice special', '3200.1236'));
  await add(dish('Soup', '3000'));
  await add(dish('Rice cakes', '1000', false));
  await add({ ...dish('Rice pudding', '2500'), section: 'Lunch specials' });
  const menu = '/food/restaurants/' + store.id + '/menu?market=TZ&area=' + area;
  const sections = '/food/restaurants/' + store.id + '/menu/sections?market=TZ&area=' + area;
  assert.deepEqual((await request(sections)).items, [{ section: 'Lunch', count: 5 }, { section: 'Lunch specials', count: 1 }]);
  const riceBudget = '&q=RiCe&maxPrice=3200.1235';
  assert.deepEqual((await request(sections + riceBudget + '&limit=1&section=Lunch')).items,
    [{ section: 'Lunch', count: 3 }, { section: 'Lunch specials', count: 1 }]);
  assert.deepEqual((await request(sections + riceBudget + '&minPrice=3200.1235')).items, [{ section: 'Lunch', count: 1 }]);
  assert.deepEqual((await request(sections + '&q=rice&maxPrice=1000')).items, []);
  await request(sections + '&minPrice=20&maxPrice=10', { expected: 400 });
  const sorted = menu + '&section=Lunch&sort=price_asc&q=rice&maxPrice=3200.1235&limit=1';
  const browse = '/food/restaurants?market=TZ&area=' + area + riceBudget + '&minPrice=3200.1234';
  assert.equal((await request(browse)).items[0].matchingDish.id, first.id);
  const a = await request(sorted);
  assert.deepEqual(a.items.map(item => item.id), [first.id]);
  await write(firstPath, dish('Plain rice', '3200.1234', false));
  assert.equal((await request(browse)).items[0].matchingDish.id, tied.id);
  assert.deepEqual((await request(sections + riceBudget)).items, [{ section: 'Lunch', count: 2 }, { section: 'Lunch specials', count: 1 }]);
  const b = await request(sorted + '&after=' + encodeURIComponent(a.nextCursor));
  assert.deepEqual(b.items.map(item => item.id), [tied.id]);
  const c = await request(sorted + '&after=' + encodeURIComponent(b.nextCursor));
  assert.deepEqual(c.items.map(item => item.id), [dearer.id]);
  assert.equal(c.nextCursor, null);
  for (const invalid of ['sort=unknown', 'sort=price_asc&before=1', 'sort=price_asc&after=1',
    'sort=price_asc&after=3200:0', 'after=3200:1']) {
    await request(menu + '&' + invalid, { expected: 400 });
  }
});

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
  assert.deepEqual((await request(browse + '&q=kitchen')).items, []);

  const dishPath = path + '/menu/' + randomUUID();
  await write(dishPath, dish, other, 404);
  await request(path + '/menu', { token: other, expected: 404 });
  const [first, same] = await Promise.all([write(dishPath, dish), write(dishPath, dish)]);
  assert.equal(first.id, same.id);
  const second = await write(path + '/menu/' + randomUUID(), { ...dish, name: 'Juice', section: 'Drinks',
    description: '100% mango', price: '1200' });
  const restaurantApi = '/food/restaurants/' + store.id;
  const menuPath = restaurantApi + '/menu?' + service;
  const sections = restaurantApi + '/menu/sections?' + service;
  assert.deepEqual(await request(sections), { items: [{ section: 'Drinks', count: 1 }, { section: 'Mains', count: 1 }] });
  await request(restaurantApi + '/menu/sections?market=TZ&area=Elsewhere', { expected: 404 });
  assert.deepEqual((await request(menuPath + '&section=Drinks')).items.map(item => item.id), [second.id]);
  assert.deepEqual((await request(menuPath + '&section=Drink')).items, []);
  await request(menuPath + '&section=%20', { expected: 400 });
  const menu = await request(menuPath + '&limit=1');
  assert.deepEqual(menu.items.map(item => item.id), [second.id]);
  assert.deepEqual((await request(menuPath + '&before=' + menu.nextCursor)).items.map(item => item.id), [first.id]);
  const nearby = await request(browse);
  assert.deepEqual(nearby.items.map(item => item.id), [store.id]);
  assert.deepEqual(nearby.items[0].matchingDish, { id: second.id, name: 'Juice', section: 'Drinks', price: '1200' });
  const itemPath = id => restaurantApi + '/menu/items/' + id;
  const previewPath = itemPath(nearby.items[0].matchingDish.id);
  assert.deepEqual(await request(previewPath + '?' + service), { restaurant: menu.restaurant, item: menu.items[0] });
  await request(previewPath + '?market=TZ&area=Elsewhere', { expected: 404 });
  await request(previewPath + '?market=KE&area=' + encodeURIComponent(area), { expected: 404 });
  await request(itemPath('invalid') + '?' + service, { expected: 400 });
  assert.deepEqual((await request('/food/restaurants?market=KE&area=' + encodeURIComponent(area))).items, []);
  assert.equal(menu.restaurant.ownerUid, undefined);
  assert.equal(menu.items[0].clientKey, undefined);
  const exactPrice = '&minPrice=9000.1234&maxPrice=9000.1234';
  assert.deepEqual((await request(menuPath + exactPrice)).items.map(item => item.id), [first.id]);
  assert.deepEqual((await request(menuPath + '&maxPrice=9000.1233')).items.map(item => item.id), [second.id]);
  assert.deepEqual((await request(browse + '&q=rice&maxPrice=1200')).items, []);
  const nameOnly = await request(browse + '&q=kitchen&maxPrice=1200');
  assert.deepEqual(nameOnly.items.map(item => item.id), [store.id]);
  assert.equal(nameOnly.items[0].matchingDish, null);
  assert.deepEqual((await request(browse + '&q=kitchen&maxPrice=0')).items, []);
  for (const invalid of ['minPrice=2&maxPrice=1', 'minPrice=-1', 'maxPrice=0.12345', 'maxPrice=']) {
    await request(menuPath + '&' + invalid, { expected: 400 });
  }
  for (const [term, id] of [['  RiCe  ', first.id], ['vegetables', first.id], ['drinks', second.id], ['%', second.id]]) {
    const filter = '&q=' + encodeURIComponent(term);
    assert.deepEqual((await request(browse + filter)).items.map(item => item.id), [store.id]);
    assert.deepEqual((await request(menuPath + filter)).items.map(item => item.id), [id]);
  }
  assert.deepEqual((await request(browse + '&q=_')).items, []);
  assert.deepEqual((await request(menuPath + '&q=kitchen')).items, []);
  await request(menuPath + '&q=%20', { expected: 400 });
  await request(browse + '&q=' + 'x'.repeat(121), { expected: 400 });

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
  const secondStore = await write(foreignPath, { ...restaurant, name: 'Second kitchen' }, other);
  const foreignDish = await write(foreignPath + '/menu/' + randomUUID(), dish, other);
  await request(itemPath(foreignDish.id) + '?' + service, { expected: 404 });
  const searchPage = await request(browse + exactPrice + '&q=rice&limit=1');
  assert.deepEqual(searchPage.items.map(item => item.id), [secondStore.id]);
  assert.equal(searchPage.items[0].matchingDish.id, foreignDish.id);
  const remaining = await request(browse + exactPrice + '&q=rice&before=' + searchPage.nextCursor);
  assert.deepEqual(remaining.items.map(item => item.id), [store.id]);
  assert.equal(remaining.items[0].matchingDish.id, first.id);
  assert.equal(remaining.nextCursor, null);
  const missing = await quote({ items: [{ itemId: 2147483647, quantity: 2 }, { itemId: foreignDish.id, quantity: 1 }] }, 409);
  assert.deepEqual(missing.unavailableItemIds, [foreignDish.id, 2147483647]);
  assert.equal(missing.availableItemsQuote, null);

  await write(dishPath, { ...dish, price: '3200' });
  assert.equal((await request(itemPath(first.id) + '?' + service)).item.price, '3200');
  assert.equal((await quote()).total, '10100');
  const availabilityPath = dishPath + '/availability';
  await write(availabilityPath, { available: false }, other, 404);
  await write(path + '/menu/' + randomUUID() + '/availability', { available: true }, owner, 404);
  await write(availabilityPath, { available: 'false' }, owner, 400);
  await write(availabilityPath, { available: false }, owner, 204);
  await write(availabilityPath, { available: false }, owner, 204);
  const ownerMenu = path + '/menu';
  const soldOut = await request(ownerMenu + '?available=false', { token: owner });
  assert.deepEqual(soldOut.items, [{ ...first, price: '3200', available: false }]);
  assert.deepEqual((await request(ownerMenu + '?available=true', { token: owner })).items, [second]);
  await request(ownerMenu + '?available=unknown', { token: owner, expected: 400 });
  await request(itemPath(first.id) + '?' + service, { expected: 404 });
  assert.deepEqual(await request(sections), { items: [{ section: 'Drinks', count: 1 }] });
  assert.deepEqual((await request(browse + '&q=test&minPrice=2000')).items, []);
  assert.deepEqual((await request(browse + '&q=rice')).items.map(item => item.id), [secondStore.id]);
  assert.deepEqual((await request(menuPath + '&q=rice')).items, []);
  assert.deepEqual((await request(browse + '&q=test')).items.map(item => item.id), [store.id]);
  await quote({}, 409);
  assert.deepEqual((await request(menuPath)).items.map(item => item.id), [second.id]);
  assert.equal((await request(path + '/menu', { token: owner })).items.length, 2);
  await write(availabilityPath, { available: true }, owner, 204);
  assert.deepEqual((await request(ownerMenu + '?available=false', { token: owner })).items, []);
  assert.equal((await request(itemPath(first.id) + '?' + service)).item.price, '3200');
  assert.equal((await quote()).total, '10100');
  await write(path, { ...restaurant, open: false });
  await request(previewPath + '?' + service, { expected: 404 });
  await request(sections, { expected: 404 });
  assert.deepEqual((await request(browse + '&q=mango')).items, []);
  await request(menuPath, { expected: 404 });
  await quote({}, 404);
  assert.ok(!(await request(browse)).items.some(item => item.id === store.id));
  assert.equal((await request('/me/food/restaurants', { token: owner })).items[0].open, false);
});
