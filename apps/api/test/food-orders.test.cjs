const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

test('the buyer can quote a previous basket at current prices and explicitly check out again', async t => {
  const [buyer, seller, outsider] = await Promise.all([member(), member(), member()]);
  const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });
  for (const token of [buyer, seller]) await put('/me', token, { displayName: 'Reorder test member' });
  const restaurant = '/me/food/restaurants/' + randomUUID();
  const original = { market: 'TZ', area: 'Original area', name: 'Test Kitchen', open: true, deliveryFee: '500' };
  const store = await put(restaurant, seller, original);
  const remove = () => request(restaurant, { method: 'DELETE', token: seller, expected: 204 });
  t.after(remove);
  const dishPath = restaurant + '/menu/' + randomUUID();
  const dish = { section: 'Main', name: 'Rice', description: 'Steamed rice', price: '1000', available: true };
  const rice = await put(dishPath, seller, dish);
  const side = await put(restaurant + '/menu/' + randomUUID(), seller, { ...dish, name: 'Beans', price: '600' });
  const orders = '/me/food/orders';
  const items = [{ itemId: rice.id, quantity: 2 }, { itemId: side.id, quantity: 1 }];
  const checkout = { restaurantId: store.id, market: 'TZ', area: original.area, currency: 'TZS',
    expectedTotal: '3100', items, deliveryAddress: 'Original address' };
  const first = await put(orders + '/' + randomUUID(), buyer, checkout);
  const own = orders + '/' + first.id;
  const current = { ...original, area: 'New area', deliveryFee: '800' };
  await put(restaurant, seller, current);
  const location = { market: 'TZ', area: current.area };
  const quote = (token, body = location, expected = 200) => request(own + '/reorder-quote', { method: 'POST', token, body, expected });
  await quote(undefined, location, 401);
  await quote(seller, location, 404);
  await quote(outsider, location, 404);
  await quote(buyer, {}, 400);
  await quote(buyer, { ...location, area: original.area }, 404);
  await put(dishPath, seller, { ...dish, available: false });
  const conflict = await quote(buyer, location, 409);
  assert.equal(conflict.code, 'DISHES_UNAVAILABLE');
  assert.deepEqual(conflict.unavailableItemIds, [rice.id]);
  const available = conflict.availableItemsQuote;
  assert.equal(available.total, '1400');
  const basketQuote = (items, expected) => request('/food/restaurants/' + store.id + '/quote',
    { method: 'POST', expected, body: { ...location, items } });
  assert.deepEqual(available, await basketQuote([items[1]], 200));
  assert.deepEqual(await basketQuote(items, 409), conflict);
  const partialPath = orders + '/' + randomUUID();
  const retryCheckout = { ...checkout, ...location, deliveryAddress: 'Current address' };
  assert.deepEqual(await put(partialPath, buyer, retryCheckout, 409), conflict);
  assert.deepEqual((await request(orders, { token: buyer })).items.map(order => order.id), [first.id]);
  const reduced = { ...retryCheckout, items: available.items.map(({ itemId, quantity }) => ({ itemId, quantity })),
    expectedTotal: available.total, currency: available.currency };
  const partial = await put(partialPath, buyer, reduced);
  assert.deepEqual(partial.items, available.items);
  assert.deepEqual(await put(partialPath, buyer, reduced), partial);
  await put(dishPath, seller, { ...dish, name: 'Brown rice', price: '1200' });
  const priced = await quote(buyer);
  assert.deepEqual(priced, await request('/food/restaurants/' + store.id + '/quote', {
    method: 'POST', body: { ...location, items },
  }));
  assert.equal(priced.total, '3800');
  assert.deepEqual(priced.items.map(item => [item.name, item.quantity]), [['Brown rice', 2], ['Beans', 1]]);
  assert.deepEqual(await quote(buyer), priced);
  assert.deepEqual((await request(orders, { token: buyer })).items.map(order => order.id), [partial.id, first.id]);
  const again = orders + '/' + randomUUID();
  const newCheckout = { ...checkout, ...location, deliveryAddress: 'New address' };
  const priceConflict = await put(again, buyer, newCheckout, 409);
  assert.equal(priceConflict.code, 'BASKET_PRICE_CHANGED');
  assert.deepEqual(priceConflict.currentQuote, priced);
  const approved = { ...newCheckout, currency: priceConflict.currentQuote.currency, expectedTotal: priceConflict.currentQuote.total };
  const second = await put(again, buyer, approved);
  assert.deepEqual(await put(again, buyer, approved), second);
  assert.notEqual(second.id, first.id);
  assert.deepEqual(second.items, priced.items);
  assert.equal(second.deliveryAddress, 'New address');
  assert.deepEqual(await request(own, { token: buyer }), first);
  await put(restaurant, seller, { ...current, open: false });
  await quote(buyer, location, 404);
  await remove();
  await quote(buyer, location, 404);
});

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
  const summary = incoming + '/summary';
  const noOrders = { PLACED: 0, CONFIRMED: 0, PREPARING: 0, OUT_FOR_DELIVERY: 0, DELIVERED: 0, REJECTED: 0 };
  await request(summary, { expected: 401 });
  assert.deepEqual(await request(summary, { token: seller }), { total: 0, active: 0, byStatus: noOrders });
  const place = orders + '/' + randomUUID();
  const checkout = { ...basket, restaurantId, deliveryAddress: '12 Test Street',
    currency: quoted.currency, expectedTotal: quoted.total };
  await put(place, undefined, checkout, 401);
  await put(place, buyer, checkout, 409);
  await put('/me', buyer, { displayName: 'Checkout buyer' });
  await put(place, buyer, { ...checkout, deliveryAddress: ' ' }, 400);
  const wrongCurrency = await put(place, buyer, { ...checkout, currency: 'USD' }, 409);
  assert.equal(wrongCurrency.code, 'BASKET_PRICE_CHANGED');
  assert.deepEqual(wrongCurrency.currentQuote, quoted);
  await put(place, buyer, { ...checkout, area: 'Elsewhere' }, 404);

  await put(dishPath, seller, { ...dish, price: '2000' });
  const changed = await put(place, buyer, checkout, 409);
  assert.equal(changed.code, 'BASKET_PRICE_CHANGED');
  assert.deepEqual(changed.currentQuote, await quote());
  const feePath = storePath + '/delivery-fee';
  await put(feePath, undefined, { deliveryFee: '150.75' }, 401);
  await put(feePath, another, { deliveryFee: '150.75' }, 404);
  for (const deliveryFee of [-1, '-1', '1.00001']) await put(feePath, seller, { deliveryFee }, 400);
  await put(feePath, seller, { deliveryFee: '150.75' }, 204);
  await put(feePath, seller, { deliveryFee: '150.75' }, 204);
  const changedAgain = await put(place, buyer, { ...checkout, expectedTotal: changed.currentQuote.total }, 409);
  assert.equal(changedAgain.code, 'BASKET_PRICE_CHANGED');
  assert.equal(changedAgain.currentQuote.total, '4250.75');
  assert.deepEqual(changedAgain.currentQuote, await quote());
  await put(storePath, seller, store);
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
  await put(feePath, seller, { deliveryFee: '0' }, 204);
  const freeDelivery = await quote();
  assert.equal(freeDelivery.deliveryFee, '0');
  assert.equal(freeDelivery.total, quoted.subtotal);
  assert.deepEqual(await request(ownRead, { token: buyer }), receipt);
  await put(feePath, seller, { deliveryFee: store.deliveryFee }, 204);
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
  assert.equal('allowedNextStatuses' in ownList.items[0], false);
  const first = await request(incoming + '?limit=1', { token: seller });
  assert.deepEqual(first.items.map(row => row.id), [separate.id]);
  assert.deepEqual(first.items[0].allowedNextStatuses, ['CONFIRMED', 'REJECTED']);
  const last = await request(incoming + '?limit=1&before=' + first.nextCursor, { token: seller });
  assert.deepEqual(last.items.map(row => row.id), [receipt.id]);
  assert.equal(last.nextCursor, null);

  const otherStorePath = '/me/food/restaurants/' + randomUUID();
  const otherStore = await put(otherStorePath, seller, { ...store, name: 'Second kitchen', deliveryFee: '0' });
  t.after(() => request(otherStorePath, { method: 'DELETE', token: seller, expected: 204 }));
  const otherDish = await put(otherStorePath + '/menu/' + randomUUID(), seller, dish);
  const otherOrder = await put(orders + '/' + randomUUID(), buyer, { ...checkout, restaurantId: otherStore.id,
    items: [{ itemId: otherDish.id, quantity: 1 }], expectedTotal: dish.price });
  const newer = await put(orders + '/' + randomUUID(), buyer, checkout);
  await put(incoming + '/' + separate.id + '/status', seller, { status: 'CONFIRMED' });
  const placedHere = '?restaurantId=' + restaurantId + '&status=PLACED';
  for (const [base, token] of [[incoming, seller], [orders, buyer]]) {
    const head = await request(base + placedHere + '&limit=1', { token });
    assert.deepEqual(head.items.map(row => row.id), [newer.id]);
    assert.equal(head.nextCursor, newer.id);
    const tail = await request(base + placedHere + '&before=' + head.nextCursor, { token });
    assert.deepEqual(tail.items.map(row => row.id), [receipt.id]);
    assert.equal(tail.nextCursor, null);
    assert.deepEqual((await request(base + '?status=PLACED', { token })).items.map(row => row.id),
      [newer.id, otherOrder.id, receipt.id]);
    assert.deepEqual((await request(base + '?restaurantId=' + otherStore.id, { token })).items.map(row => row.id), [otherOrder.id]);
    for (const invalid of ['status=UNKNOWN', 'restaurantId=0', 'restaurantId=1.2']) {
      await request(base + '?' + invalid, { token, expected: 400 });
    }
  }
  const confirmedHere = '?restaurantId=' + restaurantId + '&status=CONFIRMED';
  const confirmedRows = (await request(incoming + confirmedHere, { token: seller })).items;
  assert.deepEqual(confirmedRows.map(row => [row.id, row.allowedNextStatuses]), [[separate.id, ['PREPARING']]]);
  assert.deepEqual(await request(orders + confirmedHere, { token: buyer }), { items: [], nextCursor: null });
  assert.deepEqual(await request(incoming + confirmedHere, { token: another }), { items: [], nextCursor: null });
  await request(orders + placedHere, { expected: 401 });

  await put(incoming + '/' + otherOrder.id + '/status', seller, { status: 'REJECTED' });
  const firstStoreTotals = { total: 3, active: 3, byStatus: { ...noOrders, PLACED: 2, CONFIRMED: 1 } };
  assert.deepEqual(await request(summary, { token: seller }),
    { total: 4, active: 3, byStatus: { ...noOrders, PLACED: 2, CONFIRMED: 1, REJECTED: 1 } });
  const restaurantSummary = summary + '?restaurantId=' + restaurantId;
  assert.deepEqual(await request(restaurantSummary, { token: seller }), firstStoreTotals);
  assert.deepEqual(await request(restaurantSummary, { token: buyer }), { total: 0, active: 0, byStatus: noOrders });
  await request(summary + '?restaurantId=0', { token: seller, expected: 400 });

  await put(dishPath, seller, { ...dish, price: '3000', name: 'Changed dish' });
  await put(storePath, seller, { ...store, open: false, deliveryFee: '5000', name: 'Changed kitchen' });
  await put(orders + '/' + randomUUID(), buyer, checkout, 404);
  await removeStore();
  const active = orders + '/active';
  const activeHere = active + '?restaurantId=' + restaurantId;
  const activeHead = await request(activeHere + '&limit=1', { token: buyer });
  assert.deepEqual(activeHead.items.map(row => row.id), [newer.id]);
  assert.equal(activeHead.nextCursor, newer.id);
  assert.equal('deliveryAddress' in activeHead.items[0], false);
  assert.equal('allowedNextStatuses' in activeHead.items[0], false);
  const activeTail = await request(activeHere + '&before=' + activeHead.nextCursor, { token: buyer });
  assert.deepEqual(activeTail.items.map(row => row.id), [receipt.id]);
  assert.equal(activeTail.nextCursor, null);
  assert.deepEqual(await request(active + '?restaurantId=' + otherStore.id, { token: buyer }), { items: [], nextCursor: null });
  for (const invalid of ['restaurantId=0', 'before=-1', 'limit=51']) {
    await request(active + '?' + invalid, { token: buyer, expected: 400 });
  }
  assert.deepEqual(await request(restaurantSummary, { token: seller }), firstStoreTotals);
  assert.deepEqual((await request(incoming + placedHere, { token: seller })).items.map(row => row.id), [newer.id, receipt.id]);
  assert.deepEqual(await request(ownRead, { token: buyer }), receipt);
  assert.deepEqual(await request(merchantRead, { token: seller }), { ...receipt, allowedNextStatuses: ['CONFIRMED', 'REJECTED'] });
  assert.deepEqual(await put(place, buyer, checkout), receipt);

  const kitchen = incoming + '/kitchen';
  await request(kitchen, { expected: 401 });
  for (const invalid of ['after=-1', 'limit=51', 'restaurantId=0']) {
    await request(kitchen + '?' + invalid, { token: seller, expected: 400 });
  }
  const secondKitchenOrder = await put(orders + '/' + randomUUID(), buyer, { ...checkout, restaurantId: otherStore.id,
    items: [{ itemId: otherDish.id, quantity: 1 }], expectedTotal: dish.price });
  await put(incoming + '/' + secondKitchenOrder.id + '/status', seller, { status: 'CONFIRMED' });
  await put(incoming + '/' + newer.id + '/status', seller, { status: 'CONFIRMED' });
  await put(incoming + '/' + newer.id + '/status', seller, { status: 'PREPARING' });
  const queue = await request(kitchen, { token: seller });
  assert.deepEqual(queue.items.map(row => row.id), [separate.id, newer.id, secondKitchenOrder.id]);
  assert.deepEqual(queue.items[0], { id: separate.id, restaurantId, restaurantName: store.name,
    status: 'CONFIRMED', createdAt: separate.createdAt, allowedNextStatuses: ['PREPARING'],
    items: [{ itemId: bowl.id, name: dish.name, quantity: 2 }, { itemId: drink.id, name: 'Drink', quantity: 1 }] });
  assert.deepEqual(queue.items[1].allowedNextStatuses, ['OUT_FOR_DELIVERY']);
  const kitchenHere = kitchen + '?restaurantId=' + restaurantId;
  assert.deepEqual(await request(kitchenHere, { token: buyer }), { items: [], nextCursor: null });
  const kitchenHead = await request(kitchenHere + '&limit=1', { token: seller });
  assert.deepEqual(kitchenHead, { items: queue.items.slice(0, 1), nextCursor: separate.id });
  const kitchenTail = await request(kitchenHere + '&after=' + kitchenHead.nextCursor, { token: seller });
  assert.deepEqual(kitchenTail, { items: queue.items.slice(1, 2), nextCursor: null });
  const deliveries = incoming + '/deliveries';
  const emptyQueue = { items: [], nextCursor: null };
  await request(deliveries, { expected: 401 });
  assert.deepEqual(await request(deliveries, { token: seller }), emptyQueue);
  const dispatch = id => put(incoming + '/' + id + '/status', seller, { status: 'OUT_FOR_DELIVERY' });
  const tracking = await dispatch(newer.id);
  assert.deepEqual(await request(kitchenHere, { token: seller }), { items: queue.items.slice(0, 1), nextCursor: null });
  await dispatch(newer.id);
  for (const id of [secondKitchenOrder.id, separate.id]) {
    await put(incoming + '/' + id + '/status', seller, { status: 'PREPARING' });
    await dispatch(id);
  }
  assert.deepEqual((await request(deliveries, { token: seller })).items.map(row => row.id),
    [newer.id, secondKitchenOrder.id, separate.id]);
  const deliveriesHere = deliveries + '?restaurantId=' + restaurantId;
  assert.deepEqual(await request(deliveriesHere, { token: buyer }), emptyQueue);
  const firstDispatch = await request(deliveriesHere + '&limit=1', { token: seller });
  assert.deepEqual(firstDispatch.items, [{ id: newer.id, restaurantId, restaurantName: store.name, area: store.area,
    status: 'OUT_FOR_DELIVERY', dispatchedAt: tracking.history.at(-1).occurredAt, allowedNextStatuses: ['DELIVERED'] }]);
  await put(incoming + '/' + newer.id + '/status', seller, { status: 'DELIVERED' });
  const remaining = await request(deliveriesHere, { token: seller });
  assert.deepEqual(remaining.items.map(row => row.id), [separate.id]);
  assert.deepEqual(await request(deliveriesHere + '&after=' + firstDispatch.nextCursor, { token: seller }), remaining);
  await request(deliveries + '?after=bad', { token: seller, expected: 400 });
});
