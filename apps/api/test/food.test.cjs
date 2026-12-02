const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

function menuSection(section, count, minTotalWithDelivery) {
  return { section, count, minTotalWithDelivery, currency: 'TZS' };
}

test('restaurant discovery orders matching dishes by delivered total across pages', async t => {
  const token = await member();
  const area = randomUUID();
  const write = (path, body) => request(path, { method: 'PUT', token, body });
  await write('/me', { displayName: 'Catalog owner' });
  async function restaurant(name, deliveryFee, dishName, price) {
    const path = '/me/food/restaurants/' + randomUUID();
    const store = await write(path, { name, market: 'TZ', area, deliveryFee, open: true });
    t.after(() => request(path, { method: 'DELETE', token, expected: 204 }));
    const add = (name, price, section = 'Mains', available = true) => write(path + '/menu/' + randomUUID(),
      { name, price, section, description: name, available });
    await add(dishName, price);
    return { id: store.id, add };
  }
  const first = await restaurant('Kitchen', '2000', 'Pilau', '3000.0001');
  await first.add('Soup', '10');
  const second = await restaurant('Pilau House', '0', 'Vegetables', '5000.0001');
  const lowest = await restaurant('Lunch box', '0', 'Pilau', '4500');
  const high = await restaurant('Large orders', '900000000000', 'Pilau', '900000000000.9999');
  const last = await restaurant('Catering', '999999999999', 'Pilau', '999999999999');
  const browse = '/food/restaurants?market=TZ&area=' + area;
  const sections = '/food/restaurants/sections?market=TZ&area=' + area;
  const sorted = browse + '&q=pilau&sort=total_asc';
  const firstPage = await request(sorted + '&limit=2');
  assert.deepEqual(firstPage.items.map(r => r.id), [lowest.id, first.id]);
  assert.deepEqual(firstPage.items.map(r => r.fallbackDish), [null, null]);
  assert.equal(firstPage.nextCursor, '5000.0001:' + first.id);
  const nextPage = await request(sorted + '&limit=1&after=' + encodeURIComponent(firstPage.nextCursor));
  assert.deepEqual(nextPage.items.map(r => r.id), [second.id]);
  assert.equal(nextPage.items[0].matchingDish, null);
  const fallback = nextPage.items[0].fallbackDish;
  assert.equal(fallback.name, 'Vegetables');
  assert.equal(fallback.totalWithDelivery, '5000.0001');
  assert.equal(nextPage.nextCursor, '5000.0001:' + second.id);
  const largePage = await request(sorted + '&limit=1&after=' + encodeURIComponent(nextPage.nextCursor));
  assert.equal(largePage.nextCursor, '1800000000000.9999:' + high.id);
  const tail = await request(sorted + '&after=' + encodeURIComponent(largePage.nextCursor));
  assert.deepEqual(tail.items.map(r => r.id), [last.id]);
  assert.equal(tail.nextCursor, null);
  const capped = await request(sorted + '&maxDeliveryFee=0&maxTotalWithDelivery=5000.0001');
  assert.deepEqual(capped.items.map(r => r.id), [lowest.id, second.id]);
  const lunch = await first.add('Pilau special', '4000', 'Lunch');
  const suggestion = await second.add('Vegetable wrap', '5500', 'Lunch');
  await lowest.add('Pilau plate', '1', 'Lunch', false);
  assert.deepEqual((await request(sections)).items, [
    { section: 'Lunch', restaurantCount: 2, minTotalWithDelivery: '5500', currency: 'TZS' },
    { section: 'Mains', restaurantCount: 5, minTotalWithDelivery: '2010', currency: 'TZS' },
  ]);
  const filters = '&q=pilau&maxDeliveryFee=0&maxTotalWithDelivery=5500';
  const choices = await request(sections + filters + '&section=Mains&limit=1');
  assert.deepEqual(choices.items, [
    { section: 'Lunch', restaurantCount: 1, minTotalWithDelivery: '5500', currency: 'TZS' },
    { section: 'Mains', restaurantCount: 2, minTotalWithDelivery: '4500', currency: 'TZS' },
  ]);
  for (const { section, restaurantCount, minTotalWithDelivery } of choices.items) {
    const { items } = await request(browse + filters + '&section=' + section + '&sort=total_asc');
    assert.equal(items.length, restaurantCount);
    assert.equal((items[0].matchingDish ?? items[0].fallbackDish).totalWithDelivery, minTotalWithDelivery);
  }
  assert.deepEqual((await request(sections + '&q=%25')).items, []);
  assert.deepEqual((await request('/food/restaurants/sections?market=TZ&area=' + randomUUID())).items, []);
  await request(sections + '&minPrice=20&maxPrice=10', { expected: 400 });
  const lunchSearch = sorted + '&section=Lunch&limit=1';
  const lunchHead = await request(lunchSearch);
  assert.deepEqual(lunchHead.items.map(r => r.id), [second.id]);
  assert.equal(lunchHead.items[0].fallbackDish.id, suggestion.id);
  const lunchTail = await request(lunchSearch + '&after=' + encodeURIComponent(lunchHead.nextCursor));
  assert.deepEqual(lunchTail.items.map(r => r.id), [first.id]);
  assert.equal(lunchTail.items[0].matchingDish.id, lunch.id);
  assert.equal(lunchTail.nextCursor, null);
  await second.add('Pilau platter', '7000.1234', 'Lunch');
  const named = await request(sections + '&q=pilau&maxDeliveryFee=0');
  assert.equal(named.items.find(item => item.section === 'Lunch').minTotalWithDelivery, '7000.1234');
  assert.deepEqual((await request(lunchSearch + '&maxTotalWithDelivery=5499')).items, []);
  assert.deepEqual((await request(browse + '&section=lunch')).items, []);
  for (const invalid of ['section=%20', 'section=' + 'x'.repeat(61), 'sort=unknown', 'sort=total_asc&before=1', 'after=1:1',
    'sort=total_asc&after=1', 'sort=total_asc&after=1.00001:3', 'sort=total_asc&after=1:0']) {
    await request(browse + '&' + invalid, { expected: 400 });
  }
});

test('cheapest-first menu pages preserve search, budget and equal-price ties', async t => {
  const token = await member();
  const area = randomUUID();
  const path = '/me/food/restaurants/' + randomUUID();
  const write = (url, body) => request(url, { method: 'PUT', token, body });
  await write('/me', { displayName: 'Menu owner' });
  const store = await write(path, { name: 'Lunch shop', market: 'TZ', area, deliveryFee: '1000.25', open: true });
  t.after(() => request(path, { method: 'DELETE', token, expected: 204 }));
  const dish = (name, price, available = true) => ({ name, price, available, section: 'Lunch', description: name });
  const add = body => write(path + '/menu/' + randomUUID(), body);
  const dearer = await add(dish('Rice and beans', '3200.1235'));
  const firstPath = path + '/menu/' + randomUUID();
  const first = await write(firstPath, dish('Plain rice', '3200.1234'));
  const tied = await add(dish('Coconut rice', '3200.1234'));
  await add(dish('Rice special', '3200.1236'));
  await add(dish('Soup', '3000'));
  const cakes = await add(dish('Rice cakes', '1000', false));
  await add({ ...dish('Rice pudding', '2500'), section: 'Lunch specials' });
  const menu = '/food/restaurants/' + store.id + '/menu?market=TZ&area=' + area;
  const sections = '/food/restaurants/' + store.id + '/menu/sections?market=TZ&area=' + area;
  assert.deepEqual((await request(sections)).items, [menuSection('Lunch', 5, '4000.25'), menuSection('Lunch specials', 1, '3500.25')]);
  const riceBudget = '&q=RiCe&maxPrice=3200.1235';
  assert.deepEqual((await request(sections + riceBudget + '&limit=1&section=Lunch')).items,
    [menuSection('Lunch', 3, '4200.3734'), menuSection('Lunch specials', 1, '3500.25')]);
  assert.deepEqual((await request(sections + riceBudget + '&minPrice=3200.1235')).items, [menuSection('Lunch', 1, '4200.3735')]);
  assert.deepEqual((await request(sections + '&q=rice&maxPrice=1000')).items, []);
  await request(sections + '&minPrice=20&maxPrice=10', { expected: 400 });
  const delivered = '&q=rice&maxTotalWithDelivery=4200.3735';
  assert.deepEqual((await request(sections + delivered)).items, [menuSection('Lunch', 3, '4200.3734'), menuSection('Lunch specials', 1, '3500.25')]);
  assert.deepEqual((await request(menu + delivered + '&section=Lunch&maxPrice=3200.1234')).items.map(item => item.id),
    [tied.id, first.id]);
  assert.deepEqual((await request(menu + delivered + '&minPrice=3200.1236')).items, []);
  await request(sections + '&maxTotalWithDelivery=-1', { expected: 400 });
  const sorted = menu + delivered + '&section=Lunch&sort=price_asc&limit=1';
  const browse = '/food/restaurants?market=TZ&area=' + area + riceBudget + '&minPrice=3200.1234';
  assert.equal((await request(browse)).items[0].matchingDish.id, first.id);
  const a = await request(sorted);
  assert.deepEqual(a.items.map(item => item.id), [first.id]);
  assert.equal(a.items[0].totalWithDelivery, '4200.3734');
  await write(firstPath, dish('Plain rice', '3200.1234', false));
  const stockSearch = path + '/menu?available=false&section=Lunch&q=RiCe&limit=1';
  const stockPage = await request(stockSearch, { token });
  assert.deepEqual(stockPage.items, [cakes]);
  assert.equal(stockPage.nextCursor, cakes.id);
  const stockTail = await request(stockSearch + '&before=' + stockPage.nextCursor, { token });
  assert.deepEqual(stockTail.items, [{ ...first, available: false }]);
  assert.equal(stockTail.nextCursor, null);
  assert.equal((await request(browse)).items[0].matchingDish.id, tied.id);
  assert.deepEqual((await request(sections + riceBudget)).items, [menuSection('Lunch', 2, '4200.3734'), menuSection('Lunch specials', 1, '3500.25')]);
  const b = await request(sorted + '&after=' + encodeURIComponent(a.nextCursor));
  assert.deepEqual(b.items.map(item => item.id), [tied.id]);
  const c = await request(sorted + '&after=' + encodeURIComponent(b.nextCursor));
  assert.deepEqual(c.items.map(item => item.id), [dearer.id]);
  assert.equal(c.items[0].totalWithDelivery, '4200.3735');
  assert.equal(c.nextCursor, null);
  await request(path + '/delivery-fee', { method: 'PUT', token, body: { deliveryFee: '4300' }, expected: 204 });
  assert.deepEqual((await request(sections + riceBudget)).items, [
    menuSection('Lunch', 2, '7500.1234'), menuSection('Lunch specials', 1, '6800'),
  ]);
  const revised = await request(menu + delivered);
  assert.equal(revised.restaurant.deliveryFee, '4300');
  assert.deepEqual(revised.items, []);
  assert.equal(revised.nextCursor, null);
  assert.deepEqual((await request(sections + delivered)).items, []);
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
  assert.deepEqual(await request(sections), { items: [menuSection('Drinks', 1, '3700'), menuSection('Mains', 1, '11500.1234')] });
  await request(restaurantApi + '/menu/sections?market=TZ&area=Elsewhere', { expected: 404 });
  assert.deepEqual((await request(menuPath + '&section=Drinks')).items.map(item => item.id), [second.id]);
  assert.deepEqual((await request(menuPath + '&section=Drink')).items, []);
  await request(menuPath + '&section=%20', { expected: 400 });
  const menu = await request(menuPath + '&limit=1');
  assert.deepEqual(menu.items.map(item => item.id), [second.id]);
  assert.deepEqual((await request(menuPath + '&before=' + menu.nextCursor)).items.map(item => item.id), [first.id]);
  const nearby = await request(browse);
  assert.deepEqual(nearby.items.map(item => item.id), [store.id]);
  assert.deepEqual(nearby.items[0].matchingDish, { id: second.id, name: 'Juice', section: 'Drinks', price: '1200', totalWithDelivery: '3700' });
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
  assert.deepEqual(nameOnly.items[0].fallbackDish, nearby.items[0].matchingDish);
  const mainsOnly = await request(browse + '&q=kitchen&minPrice=9000&maxTotalWithDelivery=11500.1234');
  assert.deepEqual(mainsOnly.items[0].fallbackDish, {
    id: first.id, name: 'Rice bowl', section: 'Mains', price: '9000.1234', totalWithDelivery: '11500.1234',
  });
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
  const secondStore = await write(foreignPath, { ...restaurant, name: 'Second kitchen', deliveryFee: '0' }, other);
  const foreignDish = await write(foreignPath + '/menu/' + randomUUID(), dish, other);
  await request(itemPath(foreignDish.id) + '?' + service, { expected: 404 });
  const freeDelivery = browse + '&maxDeliveryFee=0';
  assert.deepEqual((await request(freeDelivery)).items.map(item => item.id), [secondStore.id]);
  assert.deepEqual((await request(freeDelivery + '&maxPrice=1200')).items, []);
  for (const invalid of ['-1', '1.00001', '']) await request(browse + '&maxDeliveryFee=' + invalid, { expected: 400 });
  const feeAndDish = browse + exactPrice + '&maxDeliveryFee=2500&q=rice';
  const searchPage = await request(feeAndDish + '&limit=1');
  assert.deepEqual(searchPage.items.map(item => item.id), [secondStore.id]);
  assert.equal(searchPage.items[0].matchingDish.id, foreignDish.id);
  assert.equal(searchPage.items[0].matchingDish.totalWithDelivery, dish.price);
  const foreignMenu = '/food/restaurants/' + secondStore.id + '/menu';
  assert.equal((await request(foreignMenu + '?' + service)).items[0].totalWithDelivery, dish.price);
  const remaining = await request(feeAndDish + '&before=' + searchPage.nextCursor);
  assert.deepEqual(remaining.items.map(item => item.id), [store.id]);
  assert.equal(remaining.items[0].matchingDish.id, first.id);
  assert.equal(remaining.nextCursor, null);
  await write(foreignPath + '/delivery-fee', { deliveryFee: '0.0001' }, other, 204);
  assert.deepEqual((await request(freeDelivery)).items, []);
  const feeUpdate = await request(browse + '&maxDeliveryFee=0.0001');
  assert.deepEqual(feeUpdate.items.map(item => item.id), [secondStore.id]);
  const oneDish = await request('/food/restaurants/' + secondStore.id + '/quote', { method: 'POST',
    body: { market: 'TZ', area, items: [{ itemId: foreignDish.id, quantity: 1 }] } });
  assert.equal(feeUpdate.items[0].matchingDish.totalWithDelivery, '9000.1235');
  assert.equal(feeUpdate.items[0].matchingDish.totalWithDelivery, oneDish.total);
  const updatedMenu = await request(foreignMenu + '?' + service);
  const updatedDetail = await request(foreignMenu + '/items/' + foreignDish.id + '?' + service);
  assert.equal(updatedMenu.items[0].totalWithDelivery, oneDish.total);
  assert.equal(updatedDetail.item.totalWithDelivery, oneDish.total);
  const deliveredRice = browse + '&q=rice&maxTotalWithDelivery=9000.1235&limit=1';
  const withinBudget = await request(deliveredRice);
  assert.deepEqual(withinBudget.items.map(item => item.id), [secondStore.id]);
  assert.equal(withinBudget.nextCursor, null);
  assert.deepEqual((await request(browse + '&q=rice&maxTotalWithDelivery=9000.1234')).items, []);
  assert.deepEqual((await request(deliveredRice + '&maxDeliveryFee=0')).items, []);
  const both = browse + '&q=rice&maxTotalWithDelivery=11500.1234&limit=1';
  const head = await request(both);
  assert.deepEqual(head.items.map(item => item.id), [secondStore.id]);
  assert.deepEqual((await request(both + '&before=' + head.nextCursor)).items.map(item => item.id), [store.id]);
  const byName = await request(browse + '&q=Test%20kitchen&maxTotalWithDelivery=3700');
  assert.deepEqual(byName.items.map(item => item.id), [store.id]);
  assert.equal(byName.items[0].matchingDish, null);
  assert.deepEqual((await request(browse + '&maxTotalWithDelivery=0')).items, []);
  await request(browse + '&maxTotalWithDelivery=-1', { expected: 400 });
  const missing = await quote({ items: [{ itemId: 2147483647, quantity: 2 }, { itemId: foreignDish.id, quantity: 1 }] }, 409);
  assert.deepEqual(missing.unavailableItemIds, [foreignDish.id, 2147483647]);
  assert.equal(missing.availableItemsQuote, null);

  const pricePath = dishPath + '/price';
  await write(pricePath, { price: '3200' }, other, 404);
  await write(path + '/menu/' + randomUUID() + '/price', { price: '3200' }, owner, 404);
  for (const price of [0, '0', '-1', '1.00001']) await write(pricePath, { price }, owner, 400);
  await write(pricePath, { price: '3200' }, owner, 204);
  await write(pricePath, { price: '3200' }, owner, 204);
  assert.equal((await request(itemPath(first.id) + '?' + service)).item.price, '3200');
  assert.equal((await quote()).total, '10100');
  const availabilityPath = dishPath + '/availability';
  await write(availabilityPath, { available: false }, other, 404);
  await write(path + '/menu/' + randomUUID() + '/availability', { available: true }, owner, 404);
  await write(availabilityPath, { available: 'false' }, owner, 400);
  await write(availabilityPath, { available: false }, owner, 204);
  await write(availabilityPath, { available: false }, owner, 204);
  const ownerMenu = path + '/menu';
  assert.deepEqual((await request(ownerMenu + '?q=%25', { token: owner })).items, [second]);
  assert.deepEqual((await request(ownerMenu + '?available=false&q=vegetables&section=Drinks', { token: owner })).items, []);
  await request(ownerMenu + '?q=%20', { token: owner, expected: 400 });
  await request(ownerMenu + '?section=' + 'x'.repeat(61), { token: owner, expected: 400 });
  await request(ownerMenu + '?q=rice&available=false', { token: other, expected: 404 });
  const soldOut = await request(ownerMenu + '?available=false', { token: owner });
  assert.deepEqual(soldOut.items, [{ ...first, price: '3200', available: false }]);
  assert.deepEqual((await request(ownerMenu + '?available=true', { token: owner })).items, [second]);
  await request(ownerMenu + '?available=unknown', { token: owner, expected: 400 });
  await request(itemPath(first.id) + '?' + service, { expected: 404 });
  assert.deepEqual(await request(sections), { items: [menuSection('Drinks', 1, '3700')] });
  assert.deepEqual((await request(browse + '&q=test&minPrice=2000')).items, []);
  assert.deepEqual((await request(browse + '&q=rice')).items.map(item => item.id), [secondStore.id]);
  assert.deepEqual((await request(menuPath + '&q=rice')).items, []);
  assert.deepEqual((await request(browse + '&q=test')).items.map(item => item.id), [store.id]);
  await quote({}, 409);
  assert.deepEqual((await request(menuPath)).items.map(item => item.id), [second.id]);
  assert.equal((await request(path + '/menu', { token: owner })).items.length, 2);
  await write(pricePath, { price: '3500.1234' }, owner, 204);
  assert.deepEqual((await request(ownerMenu + '?available=false', { token: owner })).items,
    [{ ...first, price: '3500.1234', available: false }]);
  await write(availabilityPath, { available: true }, owner, 204);
  assert.deepEqual((await request(ownerMenu + '?available=false', { token: owner })).items, []);
  assert.equal((await request(itemPath(first.id) + '?' + service)).item.price, '3500.1234');
  assert.equal((await quote()).total, '10700.2468');
  const openPath = path + '/open';
  await write(openPath, { open: false }, other, 404);
  await write(openPath, { open: 'false' }, owner, 400);
  await write('/me/food/restaurants/' + randomUUID() + '/open', { open: true }, owner, 404);
  await write(openPath, { open: false }, owner, 204);
  await write(openPath, { open: false }, owner, 204);
  await request(previewPath + '?' + service, { expected: 404 });
  await request(sections, { expected: 404 });
  assert.deepEqual((await request(browse + '&q=mango')).items, []);
  await request(menuPath, { expected: 404 });
  await quote({}, 404);
  assert.ok(!(await request(browse)).items.some(item => item.id === store.id));
  assert.equal((await request('/me/food/restaurants', { token: owner })).items[0].open, false);
  await write(openPath, { open: true }, owner, 204);
  assert.deepEqual((await request(menuPath)).restaurant, menu.restaurant);
  assert.equal((await quote()).total, '10700.2468');
});
