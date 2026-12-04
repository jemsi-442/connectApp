const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

const inbox = '/me/messages';
const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });

test('one inbox keeps Friends and separate jobs distinct, with participant-only search, archive and read state', async t => {
  const [customer, provider, outsider] = await Promise.all([member(), member(), member()]);
  const area = randomUUID();
  const identities = [];
  for (const [token, name] of [[customer, 'Buyer'], [provider, 'Jamie']]) {
    identities.push(await put('/me', token, { displayName: name }));
    await put('/me/connect/friends-profile', token, { market: 'TZ', area, discoverable: true });
  }
  const serviceKey = randomUUID();
  const details = { name: 'Brightline', category: 'TECHNICIAN', description: 'Installation', market: 'TZ', areas: [area],
    available: true, services: [{ key: serviceKey, name: 'Wi-Fi setup', startingPrice: '45000' }] };
  const { id: providerId } = await put('/me/services/provider', provider, details);
  t.after(() => put('/me/services/provider', provider, { ...details, available: false }));
  const job = () => put('/me/services/requests/' + randomUUID(), customer, { providerId, serviceKey, area, market: 'TZ',
    currency: 'TZS', expectedStartingPrice: '45000', title: 'Router', description: 'Set up Wi-Fi.' });
  const [a, b] = await Promise.all([job(), job()]);
  const list = (suffix = '', token = customer) => request(inbox + suffix, { token });
  const badge = (token = customer) => list('/marketplace/unread-count', token);
  const chat = id => '/me/services/conversations/' + id;
  const send = (id, token, text) => put(chat(id) + '/messages/' + randomUUID(), token, { text });
  const direct = () => put('/me/connect/conversations/' + identities[0].memberId + '/messages/' + randomUUID(), provider, { text: 'Hello from Friends' });
  const archive = (kind, id, token, archived, expected = 204) => put(inbox + '/' + kind + '/' + id + '/archive', token, { archived }, expected);
  const readThrough = (requestId, id, token, expected = 204) => put(chat(requestId) + '/read/' + id, token, {}, expected);

  await request(inbox, { expected: 401 });
  await request(inbox + '/marketplace/unread-count', { expected: 401 });
  assert.deepEqual(await list(), { items: [], nextCursor: null, unreadThreads: 0 });
  const dm = await direct();
  const first = await send(a.id, provider, 'First message: route_A\\B');
  const next = await send(a.id, provider, 'Second message');
  const other = await send(b.id, customer, 'Another job');
  const all = await list();
  assert.equal(all.items.length, 3);
  assert.equal(all.unreadThreads, 2);
  assert.deepEqual(await badge(), { unreadThreads: 1 });
  assert.deepEqual(await badge(outsider), { unreadThreads: 0 });
  const withProvider = '?memberId=' + identities[1].memberId;
  assert.deepEqual(await list(withProvider), all);
  assert.deepEqual((await list(withProvider, outsider)).items, []);
  assert.deepEqual(await list('?memberId=' + randomUUID()), { items: [], nextCursor: null, unreadThreads: 2 });
  const friends = all.items.find(row => row.kind === 'FRIENDS');
  assert.equal(friends.requestId, undefined);
  assert.equal(friends.firstUnreadMessageId, dm.id);
  assert.deepEqual(friends.member, identities[1]);
  assert.deepEqual(friends.latestMessage, { ...dm, sentByMe: false });
  assert.deepEqual(await list(withProvider + '&kind=FRIENDS&q=Jamie'), { items: [friends], nextCursor: null, unreadThreads: 2 });
  const serviceHead = await list('?kind=SERVICE&limit=1');
  const marketHead = await list('?kind=MARKETPLACE&limit=1');
  const marketTail = await list('?kind=MARKETPLACE&limit=1&before=' + encodeURIComponent(marketHead.nextCursor));
  assert.deepEqual([...marketHead.items, ...marketTail.items], all.items.filter(row => row.kind !== 'FRIENDS'));
  assert.deepEqual((await list('?kind=MARKETPLACE&q=FROM%20friends')).items, []);
  assert.ok(serviceHead.nextCursor);
  const serviceTail = await list('?kind=SERVICE&limit=1&before=' + encodeURIComponent(serviceHead.nextCursor));
  assert.deepEqual([...serviceHead.items, ...serviceTail.items], all.items.filter(row => row.kind === 'SERVICE'));
  assert.equal(serviceTail.nextCursor, null);
  assert.deepEqual(await list('?kind=FOOD'), { items: [], nextCursor: null, unreadThreads: 2 });
  await request(inbox + '?kind=UNKNOWN', { token: customer, expected: 400 });
  const service = all.items.find(row => row.requestId === a.id);
  assert.equal(service.serviceName, 'Wi-Fi setup');
  assert.equal(service.providerName, 'Brightline');
  assert.equal(service.unreadCount, 2);
  assert.equal(service.firstUnreadMessageId, first.id);
  const jobFilter = '?requestId=' + a.id;
  assert.deepEqual(await list(jobFilter), { items: [service], nextCursor: null, unreadThreads: 2 });
  assert.deepEqual((await list(jobFilter + '&q=Another%20job')).items, []);
  assert.deepEqual((await list(jobFilter, outsider)).items, []);
  const unreadPage = await request(chat(a.id) + '?from=' + service.firstUnreadMessageId, { token: customer });
  assert.deepEqual(unreadPage.items, [first, next]);
  assert.equal(service.latestMessage.id, next.id);
  assert.equal(service.latestMessage.sentByMe, false);
  assert.equal(all.items.find(row => row.requestId === b.id).latestMessage.sentByMe, true);
  assert.equal(all.items.find(row => row.requestId === b.id).firstUnreadMessageId, undefined);
  assert.equal((await list('?folder=unread')).items.length, 2);
  assert.equal((await list('?q=brightLINE')).items.length, 2);
  assert.equal((await list('?q=wi-fi')).items.length, 2);
  assert.equal((await list('?q=Jamie')).items.length, 3);
  const [directHit] = (await list('?q=FROM%20friends')).items;
  assert.deepEqual(directHit, { ...friends, matchedMessageId: dm.id });
  const directHistory = await request('/me/connect/conversations/' + directHit.member.memberId + '?from=' + directHit.matchedMessageId, { token: customer });
  assert.deepEqual(directHistory.items, [friends.latestMessage]);
  const [oldHit] = (await list('?q=route_A&folder=unread')).items;
  assert.deepEqual(oldHit, { ...service, matchedMessageId: first.id });
  const openHit = await request(chat(oldHit.requestId) + '?from=' + oldHit.matchedMessageId + '&limit=1', { token: customer });
  assert.deepEqual(openHit.items, [first]);
  assert.equal(openHit.nextCursor, first.id);
  const continuation = await request(chat(oldHit.requestId) + '?after=' + openHit.nextCursor, { token: customer });
  assert.deepEqual(continuation.items, [next]);
  for (const invalid of ['from=0', 'from=1&after=0', 'from=1&before=2']) {
    await request(chat(a.id) + '?' + invalid, { token: customer, expected: 400 });
  }
  await request(chat(a.id) + '?from=' + first.id, { token: outsider, expected: 404 });
  assert.deepEqual((await list('?q=_')).items, [oldHit]);
  assert.deepEqual((await list('?q=route_A', outsider)).items, []);
  const matchPage = await list('?q=message&limit=1');
  assert.deepEqual(matchPage.items, [{ ...service, matchedMessageId: next.id }]);
  assert.equal(matchPage.nextCursor, null);
  assert.deepEqual(await list('?q=%25'), { items: [], unreadThreads: 2, nextCursor: null });
  const preview = await list('?limit=1');
  const tail = await list('?before=' + encodeURIComponent(preview.nextCursor));
  assert.deepEqual([...preview.items, ...tail.items], all.items);
  await request(inbox + '?folder=oops', { token: customer, expected: 400 });
  await request(inbox + '?before=oops', { token: customer, expected: 400 });
  for (const invalid of ['memberId=Jamie', 'memberId=', 'orderId=0', 'requestId=invalid', 'orderId=2147483648', 'requestId=1&orderId=1']) {
    await request(inbox + '?' + invalid, { token: customer, expected: 400 });
  }
  assert.deepEqual(await list('', outsider), { items: [], nextCursor: null, unreadThreads: 0 });

  await archive('friends', dm.id, outsider, true, 404);
  await archive('service', next.id, outsider, true, 404);
  await readThrough(a.id, next.id, outsider, 404);
  await readThrough(a.id, other.id, customer, 404);
  await archive('service', next.id, customer, true);
  await archive('service', next.id, customer, true);
  assert.deepEqual((await list('?folder=archive')).items, [{ ...service, archived: true }]);
  assert.deepEqual((await list('?folder=archive&kind=FRIENDS')).items, []);
  assert.deepEqual((await list('?q=route_A')).items, []);
  assert.deepEqual((await list('?folder=archive&q=route_A')).items, [{ ...oldHit, archived: true }]);
  assert.deepEqual((await list(withProvider + '&folder=archive&q=route_A')).items, [{ ...oldHit, archived: true }]);
  assert.equal((await list()).unreadThreads, 1);
  assert.deepEqual(await badge(), { unreadThreads: 0 });
  assert.equal((await list('', provider)).items.length, 3);
  await archive('service', next.id, customer, false);
  assert.deepEqual(await badge(), { unreadThreads: 1 });
  assert.equal((await list()).unreadThreads, 2);
  const [newer] = await Promise.all([send(a.id, provider, 'New after the preview'),
    archive('service', next.id, customer, true), readThrough(a.id, next.id, customer)]);
  const refreshed = (await list('?folder=unread')).items.find(row => row.requestId === a.id);
  assert.equal(refreshed.latestMessage.id, newer.id);
  assert.equal(refreshed.unreadCount, 1);
  assert.equal(refreshed.firstUnreadMessageId, newer.id);
  assert.equal(refreshed.archived, false);
  const searchHistory = suffix => request(chat(a.id) + '?q=MeSsAgE&limit=1' + suffix, { token: customer });
  const latestMatch = await searchHistory('');
  assert.deepEqual(latestMatch.items, [next]);
  assert.equal(latestMatch.nextCursor, next.id);
  const earlierMatch = await searchHistory('&before=' + latestMatch.nextCursor);
  assert.deepEqual(earlierMatch.items, [first]);
  assert.equal(earlierMatch.nextCursor, null);
  assert.deepEqual((await searchHistory('&from=' + first.id)).items, [first]);
  assert.deepEqual((await searchHistory('&after=' + first.id)).items, [next]);
  for (const literal of ['_', '\\']) {
    const result = await request(chat(a.id) + '?q=' + encodeURIComponent(literal), { token: customer });
    assert.deepEqual(result.items, [first]);
  }
  assert.deepEqual((await request(chat(a.id) + '?q=%25', { token: customer })).items, []);
  assert.deepEqual((await request(chat(b.id) + '?q=message', { token: customer })).items, []);
  await request(chat(a.id) + '?q=message', { token: outsider, expected: 404 });
  for (const invalid of ['%20', 'x'.repeat(121)]) {
    await request(chat(a.id) + '?q=' + invalid, { token: customer, expected: 400 });
  }
  assert.deepEqual((await list('?folder=unread')).items.find(row => row.requestId === a.id), refreshed);
  await readThrough(a.id, newer.id, customer);
  await readThrough(a.id, first.id, customer);
  assert.equal((await list()).items.find(row => row.requestId === a.id).firstUnreadMessageId, undefined);
  await archive('friends', dm.id, customer, true);
  assert.deepEqual(await list('?folder=unread'), { items: [], nextCursor: null, unreadThreads: 0 });
  assert.equal((await list('?folder=archive')).items[0].kind, 'FRIENDS');
  await direct();
  assert.equal((await list()).unreadThreads, 1);
  assert.equal((await list('?folder=archive')).items.length, 0);
  assert.equal((await list('?folder=unread', provider)).items[0].requestId, b.id);
});
