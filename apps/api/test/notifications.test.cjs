const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { setTimeout: delay } = require('node:timers/promises');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

const inbox = '/me/notifications';

async function waitForInbox(token, count) {
  const deadline = Date.now() + 15000;
  while (true) {
    const result = await request(inbox, { token });
    if (result.items.length >= count) return result;
    assert.ok(Date.now() < deadline, 'Timed out waiting for the notification worker');
    await delay(200);
  }
}

test('order inbox routes to the right member and keeps the first read timestamp', async t => {
  const [merchant, buyer, outsider] = await Promise.all([member(), member(), member()]);
  const put = (path, token, body) => request(path, { method: 'PUT', token, body });
  await request(inbox, { expected: 401 });
  await request(inbox + '?unread=other', { token: buyer, expected: 400 });
  for (const token of [merchant, buyer]) await put('/me', token, { displayName: 'Inbox member' });
  const storePath = '/me/food/restaurants/' + randomUUID();
  const area = 'Test area';
  const store = await put(storePath, merchant, { name: 'Inbox kitchen', area, market: 'TZ', open: true, deliveryFee: '100' });
  t.after(() => request(storePath, { method: 'DELETE', token: merchant, expected: 204 }));
  const dish = await put(storePath + '/menu/' + randomUUID(), merchant, {
    name: 'Rice', section: 'Mains', description: 'Rice bowl', price: '500', available: true,
  });

  const place = '/me/food/orders/' + randomUUID();
  const body = { area, market: 'TZ', restaurantId: store.id, deliveryAddress: 'Test address',
    items: [{ itemId: dish.id, quantity: 1 }], currency: 'TZS', expectedTotal: '600' };
  const order = await put(place, buyer, body);
  await put(place, buyer, body);
  const received = await waitForInbox(merchant, 1);
  assert.equal(received.items.length, 1);
  const incoming = received.items[0];
  assert.deepEqual(incoming, { id: incoming.id, orderId: order.id, type: 'FOOD_ORDER_PLACED',
    status: 'PLACED', createdAt: order.createdAt, readAt: null });
  assert.equal(received.unreadCount, 1);
  const statusPath = '/me/food/incoming-orders/' + order.id + '/status';
  await Promise.all([put(statusPath, merchant, { status: 'CONFIRMED' }), put(statusPath, merchant, { status: 'CONFIRMED' })]);
  const preparing = await put(statusPath, merchant, { status: 'PREPARING' });
  const updates = await waitForInbox(buyer, 2);
  assert.equal(updates.unreadCount, 2);
  assert.deepEqual(updates.items.map(row => row.status), ['PREPARING', 'CONFIRMED']);
  assert.ok(updates.items.every(row => row.orderId === order.id && row.type === 'FOOD_ORDER_STATUS_CHANGED'));
  assert.equal(updates.items[0].createdAt, preparing.history.at(-1).occurredAt);
  assert.deepEqual((await request(inbox, { token: outsider })).items, []);
  const first = await request(inbox + '?limit=1', { token: buyer });
  const second = await request(inbox + '?limit=1&before=' + first.nextCursor, { token: buyer });
  assert.deepEqual(second.items, updates.items.slice(1));
  assert.equal(second.unreadCount, 2);
  assert.equal(second.nextCursor, null);
  const read = (id, token, expected) => request(inbox + '/' + id + '/read', { method: 'PUT', token, expected });
  await read(incoming.id, undefined, 401);
  await read(incoming.id, buyer, 404);
  await read(updates.items[0].id, outsider, 404);
  await Promise.all([read(updates.items[0].id, buyer, 204), read(updates.items[0].id, buyer, 204)]);
  const seen = await request(inbox, { token: buyer });
  assert.ok(Number.isFinite(Date.parse(seen.items[0].readAt)));
  await read(updates.items[0].id, buyer, 204);
  assert.deepEqual(await request(inbox, { token: buyer }), seen);
  const remaining = await request(inbox + '?unread=true', { token: buyer });
  assert.deepEqual(remaining.items, [updates.items[1]]);
  assert.equal(remaining.unreadCount, 1);
  assert.deepEqual(await request(inbox, { token: merchant }), received);

  const bulk = (id, token, expected = 204) => request(inbox + '/' + id + '/read-through', { method: 'PUT', token, expected });
  assert.equal(second.readThroughId, updates.readThroughId);
  assert.equal(remaining.readThroughId, updates.readThroughId);
  assert.equal((await request(inbox, { token: outsider })).readThroughId, null);
  await bulk(updates.readThroughId, undefined, 401);
  await bulk(updates.readThroughId, outsider, 404);
  await bulk(incoming.id, buyer, 404);
  await bulk('invalid', buyer, 400);
  await Promise.all([bulk(updates.readThroughId, buyer), bulk(updates.readThroughId, buyer)]);
  const marked = await request(inbox, { token: buyer });
  assert.equal(marked.unreadCount, 0);
  assert.equal(marked.items[0].readAt, seen.items[0].readAt);
  assert.ok(Number.isFinite(Date.parse(marked.items[1].readAt)));
  await put(statusPath, merchant, { status: 'OUT_FOR_DELIVERY' });
  const fresh = await waitForInbox(buyer, 3);
  await bulk(updates.readThroughId, buyer);
  assert.deepEqual(await request(inbox, { token: buyer }), fresh);
  assert.deepEqual(fresh.items.slice(1), marked.items);
  assert.equal(fresh.unreadCount, 1);
  assert.deepEqual(await request(inbox, { token: merchant }), received);
});

test('chat alerts identify the incoming message and its private destination across Friends, Assets and Food', async t => {
  const [buyer, owner, outsider] = await Promise.all([member(), member(), member()]);
  const area = randomUUID();
  const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });
  const remove = path => request(path, { method: 'DELETE', token: owner, expected: 204 });
  const [buyerProfile, ownerProfile] = await Promise.all([[buyer, 'Alex'], [owner, 'Maya']].map(async ([token, displayName]) => {
    const profile = await put('/me', token, { displayName });
    await put('/me/connect/friends-profile', token, { market: 'TZ', area, discoverable: true });
    return profile;
  }));
  const listingPath = '/me/assets/' + randomUUID();
  const restaurantPath = '/me/food/restaurants/' + randomUUID();
  t.after(() => Promise.all([remove(listingPath), remove(restaurantPath)]));
  const listing = await put(listingPath, owner, { market: 'TZ', area, category: 'ROOM', terms: 'MONTHLY_RENT',
    price: '320000', status: 'PUBLISHED', title: 'Garden studio', description: 'Room overlooking the garden.' });
  const store = await put(restaurantPath, owner, { market: 'TZ', area, name: 'Kitchen', open: true, deliveryFee: '0' });
  const dish = await put(restaurantPath + '/menu/' + randomUUID(), owner, {
    section: 'Mains', name: 'Rice', description: 'Steamed rice', available: true, price: '4500',
  });
  const order = await put('/me/food/orders/' + randomUUID(), buyer, { market: 'TZ', area, restaurantId: store.id,
    deliveryAddress: 'Test street', items: [{ itemId: dish.id, quantity: 1 }], expectedTotal: '4500', currency: 'TZS' });

  async function send(path, token, text) {
    const messagePath = path + '/messages/' + randomUUID();
    const [first, retry] = await Promise.all([put(messagePath, token, { text }), put(messagePath, token, { text })]);
    assert.deepEqual(first, retry);
    return first;
  }
  const friendPath = '/me/connect/conversations/';
  const friend = await send(friendPath + ownerProfile.memberId, buyer, 'See you at the meetup.');
  const asset = await send('/me/assets/listings/' + listing.id, buyer, 'Can I view the room?');
  const assetPath = '/me/assets/conversations/' + asset.conversationId;
  const reply = await send(assetPath, owner, 'Friday works.');
  const foodPath = '/me/food/conversations/' + order.id;
  const food = await send(foodPath, owner, 'Your order is ready.');

  await put('/me/blocks/' + buyerProfile.memberId, owner, {});
  await put(foodPath + '/messages/' + randomUUID(), buyer, { text: 'Blocked' }, 403);
  await remove(listingPath);
  const [toOwner, toBuyer] = await Promise.all([waitForInbox(owner, 3), waitForInbox(buyer, 2)]);
  function verify(rows, type, message, route) {
    const item = rows.find(row => row.type === type);
    assert.ok(item);
    assert.deepEqual(item, { id: item.id, type, messageId: message.id, ...route, createdAt: message.createdAt, readAt: null });
    return item;
  }
  assert.equal(toOwner.unreadCount, 3);
  assert.equal(toBuyer.unreadCount, 2);
  const directAlert = verify(toOwner.items, 'FRIENDS_MESSAGE_RECEIVED', friend, { memberId: buyerProfile.memberId });
  verify(toOwner.items, 'ASSET_MESSAGE_RECEIVED', asset, { conversationId: asset.conversationId });
  const replyAlert = verify(toBuyer.items, 'ASSET_MESSAGE_RECEIVED', reply, { conversationId: asset.conversationId });
  const foodAlert = verify(toBuyer.items, 'FOOD_MESSAGE_RECEIVED', food, { orderId: order.id });
  for (const [path, token, id] of [[friendPath + directAlert.memberId, owner, friend.id],
    ['/me/assets/conversations/' + replyAlert.conversationId, buyer, reply.id],
    ['/me/food/conversations/' + foodAlert.orderId, buyer, food.id]]) {
    const history = await request(path, { token });
    assert.ok(history.items.some(row => row.id === id));
    await request(path, { token: outsider, expected: 404 });
  }
  assert.equal((await request(inbox, { token: outsider })).unreadCount, 0);
  await put(inbox + '/' + foodAlert.id + '/read', owner, {}, 404);
  await put(inbox + '/' + foodAlert.id + '/read', buyer, {}, 204);
  assert.deepEqual((await request(inbox + '?unread=true', { token: buyer })).items, [replyAlert]);
  const threads = await request('/me/messages?folder=unread', { token: buyer });
  assert.equal(threads.items.find(row => row.kind === 'FOOD').unreadCount, 1);
});
