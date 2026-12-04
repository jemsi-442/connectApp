const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });
const remove = (path, token) => request(path, { method: 'DELETE', token, expected: 204 });
const chat = id => '/me/food/conversations/' + id;
const inbox = (token, query = '') => request('/me/messages' + query, { token });
const send = (order, token, text, key = randomUUID(), expected) =>
  put(chat(order.id) + '/messages/' + key, token, { text }, expected);
const read = (order, token, id, expected = 204) => put(chat(order.id) + '/read/' + id, token, {}, expected);
const archive = (token, id, expected = 204) => put('/me/messages/food/' + id + '/archive', token, { archived: true }, expected);

test('food chat keeps order receipts distinct and scopes inbox, replies and read state to participants', async t => {
  const [buyer, merchant, other] = await Promise.all([member(), member(), member()]);
  const [buyerProfile, merchantProfile] = await Promise.all([[buyer, 'Alex'], [merchant, 'Maya'], [other, 'Alex']]
    .map(([token, displayName]) => put('/me', token, { displayName })));
  const storePath = '/me/food/restaurants/' + randomUUID();
  const name = 'Kisiwa Kitchen';
  const area = randomUUID();
  const store = await put(storePath, merchant, { name, market: 'TZ', area, open: true, deliveryFee: '0' });
  t.after(() => remove(storePath, merchant));
  const dish = await put(storePath + '/menu/' + randomUUID(), merchant, {
    name: 'Rice', description: 'Steamed rice', price: '4500', section: 'Mains', available: true,
  });
  const place = token => put('/me/food/orders/' + randomUUID(), token, { restaurantId: store.id, market: 'TZ', area,
    deliveryAddress: 'Test street', items: [{ itemId: dish.id, quantity: 1 }], expectedTotal: '4500', currency: 'TZS' });
  const [one, two, three] = await Promise.all([place(buyer), place(buyer), place(other)]);
  await request(chat(one.id), { expected: 401 });
  const empty = await request(chat(one.id), { token: buyer });
  assert.deepEqual(empty, { orderId: one.id, restaurantName: name, status: 'PLACED', viewerRole: 'BUYER',
    member: merchantProfile, items: [], nextCursor: null });
  assert.deepEqual((await inbox(merchant)).items, []);
  const self = await place(merchant);
  await send(self, merchant, 'Self', randomUUID(), 404);

  const key = randomUUID();
  const [first, again] = await Promise.all([send(one, buyer, 'Please ring the bell.', key), send(one, buyer, 'Please ring the bell.', key)]);
  assert.deepEqual(again, first);
  await send(one, buyer, 'Different text', key, 409);
  const second = await send(two, buyer, 'A separate order.', key);
  await send(three, other, 'I will meet you outside.', key);
  await send(one, other, 'Unrelated', key, 404);
  await request(chat(one.id), { token: other, expected: 404 });
  await read(one, other, first.id, 404);
  await read(one, merchant, second.id, 404);
  await archive(other, first.id, 404);

  const found = await inbox(merchant, '?kind=FOOD&folder=unread&q=kIsIwA');
  assert.deepEqual(await inbox(merchant, '?kind=MARKETPLACE&folder=unread&q=kIsIwA'), found);
  assert.equal(found.unreadThreads, 3);
  assert.deepEqual(await inbox(merchant, '/marketplace/unread-count'), { unreadThreads: 3 });
  assert.deepEqual(found.items.map(i => i.orderId), [three.id, two.id, one.id]);
  assert.deepEqual(found.items[2], { kind: 'FOOD', orderId: one.id, restaurantName: name, member: buyerProfile,
    latestMessage: { ...first, sentByMe: false }, unreadCount: 1, firstUnreadMessageId: first.id, archived: false });
  const receipt = '?orderId=' + one.id;
  const buyerOrders = await inbox(merchant, '?memberId=' + buyerProfile.memberId);
  assert.deepEqual(buyerOrders.items.map(item => item.orderId), [two.id, one.id]);
  assert.equal(buyerOrders.unreadThreads, 3);
  assert.deepEqual(await inbox(merchant, receipt + '&folder=unread&q=kIsIwA'), {
    items: [found.items[2]], nextCursor: null, unreadThreads: 3,
  });
  assert.deepEqual((await inbox(buyer, receipt)).items.map(item => item.orderId), [one.id]);
  assert.deepEqual((await inbox(other, receipt)).items, []);
  const head = await inbox(merchant, '?limit=1');
  const tail = await inbox(merchant, '?before=' + encodeURIComponent(head.nextCursor));
  assert.deepEqual([...head.items, ...tail.items], found.items);
  await archive(merchant, first.id);
  assert.deepEqual(await inbox(merchant, receipt), { items: [], nextCursor: null, unreadThreads: 2 });
  assert.deepEqual((await inbox(merchant, receipt + '&folder=archive')).items, [{ ...found.items[2], archived: true }]);
  assert.equal((await inbox(merchant)).unreadThreads, 2);
  assert.equal((await inbox(merchant, '?folder=archive')).items[0].orderId, one.id);
  assert.equal((await inbox(buyer, '?folder=archive')).items.length, 0);
  const followUp = await send(one, buyer, 'Use the side door.');
  await read(one, merchant, first.id);
  await archive(merchant, first.id);
  const pending = (await inbox(merchant, '?folder=unread')).items.find(item => item.orderId === one.id);
  assert.equal(pending.unreadCount, 1);
  assert.equal(pending.firstUnreadMessageId, followUp.id);
  assert.equal((await inbox(merchant, '?folder=archive')).items.length, 0);
  await read(one, merchant, followUp.id);

  // The receipt is the chat context even after the restaurant has removed its catalog.
  await remove(storePath, merchant);
  await put('/me/food/incoming-orders/' + one.id + '/status', merchant, { status: 'REJECTED' });
  const reply = await send(one, merchant, 'We ran out of rice.', key);
  const bell = await inbox(merchant, '?q=ring%20the%20bell');
  assert.deepEqual(bell.items.map(m => m.latestMessage.id), [reply.id]);
  assert.equal(bell.items[0].matchedMessageId, first.id);
  const bellPage = await request(chat(one.id) + '?from=' + bell.items[0].matchedMessageId + '&limit=1', { token: merchant });
  assert.deepEqual(bellPage.items, [{ ...first, sentByMe: false }]);
  const bellMatches = await request(chat(one.id) + '?q=bell', { token: merchant });
  assert.deepEqual(bellMatches.items, [{ ...first, sentByMe: false }]);
  assert.deepEqual((await inbox(other, '?q=ring%20the%20bell')).items, []);
  const last = await request(chat(one.id) + '?limit=1', { token: merchant });
  assert.equal(last.viewerRole, 'MERCHANT');
  assert.deepEqual(last.member, buyerProfile);
  assert.equal(last.status, 'REJECTED');
  assert.equal(last.restaurantName, name);
  assert.deepEqual(last.items, [reply]);
  assert.equal(last.nextCursor, reply.id);
  const before = await request(chat(one.id) + '?before=' + reply.id, { token: buyer });
  assert.deepEqual(before.items, [followUp, first]);
  await put('/me/blocks/' + buyerProfile.memberId, merchant, {});
  await send(one, buyer, 'Blocked', randomUUID(), 403);
  await send(one, merchant, 'Blocked reply', randomUUID(), 403);
  assert.deepEqual(await send(one, buyer, first.text, key), first);
  const later = await request(chat(one.id) + '?after=' + followUp.id, { token: buyer });
  assert.deepEqual(later.items, [{ ...reply, sentByMe: false }]);
  await read(one, buyer, reply.id);
  assert.equal((await inbox(buyer)).unreadThreads, 0);
});
