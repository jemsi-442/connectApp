const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

test('discover a provider in a covered area and submit a private service request', async t => {
  const [provider, customer, stranger] = await Promise.all([member(), member(), member()]);
  const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });
  const ownerPath = '/me/services/provider';
  const area = 'Test ' + randomUUID();
  const service = { key: randomUUID(), name: 'Router installation', startingPrice: '45000' };
  const profile = { name: 'Home Tech', description: 'Home networking services', market: 'TZ', category: 'TECHNICIAN',
    available: false, areas: [area, 'Second ' + area], services: [service,
      { key: randomUUID(), name: 'Network check', startingPrice: '30000' }] };
  const browse = '/services/providers';
  const filter = '?market=tz&area=' + encodeURIComponent(area.toUpperCase());
  await put(ownerPath, undefined, profile, 401);
  await put(ownerPath, provider, profile, 409);
  await put('/me', provider, { displayName: 'Provider' });
  const [draft, retry] = await Promise.all([put(ownerPath, provider, profile), put(ownerPath, provider, profile)]);
  assert.deepEqual(retry, draft);
  const publicPath = browse + '/' + draft.id;
  assert.deepEqual((await request(browse + filter)).items, []);
  await request(publicPath + filter, { expected: 404 });
  await put(ownerPath, provider, { ...profile, areas: [area, area.toUpperCase()] }, 400);
  await put(ownerPath, provider, { ...profile, services: [service, service] }, 400);
  await put(ownerPath, provider, { ...profile, available: true });
  t.after(() => put(ownerPath, provider, profile));
  assert.deepEqual((await request(ownerPath, { token: provider })).services, draft.services);
  await request(ownerPath, { token: stranger, expected: 404 });
  const cards = await request(browse + filter + '&category=TECHNICIAN');
  assert.equal(cards.items[0].startingPrice, '30000');
  assert.equal(cards.items[0].currency, 'TZS');
  assert.deepEqual((await request(browse + filter + '&category=PLUMBER')).items, []);
  await request(browse + filter + '&category=WRONG', { expected: 400 });
  const detail = await request(publicPath + '?market=TZ&area=' + encodeURIComponent('Second ' + area));
  assert.equal(detail.services.length, 2);
  assert.equal(detail.ownerUid, undefined);
  await request(publicPath + '?market=TZ&area=Elsewhere', { expected: 404 });

  const mine = '/me/services/requests';
  const incoming = '/me/services/incoming-requests';
  const path = mine + '/' + randomUUID();
  const job = { providerId: draft.id, serviceKey: service.key, market: 'TZ', area,
    currency: 'TZS', expectedStartingPrice: '45000', title: 'Set up Wi-Fi', description: 'Install the new router.',
    preferredTime: 'Saturday morning', budget: '50000' };
  await put(path, undefined, job, 401);
  await put(path, customer, job, 409);
  await put('/me', customer, { displayName: 'Customer' });
  await put(path, provider, job, 409);
  await put(path, customer, { ...job, currency: 'USD' }, 409);
  await put(path, customer, { ...job, expectedStartingPrice: '50' }, 409);
  await put(path, customer, { ...job, area: 'Elsewhere' }, 404);
  await put(path, customer, { ...job, budget: '-100' }, 400);
  await put(path, customer, { ...job, serviceKey: randomUUID() }, 409);
  const [receipt, repeated] = await Promise.all([put(path, customer, job),
    put(path, customer, { ...job, area: area.toLowerCase(), expectedStartingPrice: '45000.0', budget: '50000.00' })]);
  assert.deepEqual(repeated, receipt);
  assert.equal(receipt.status, 'RECEIVED');
  assert.equal(receipt.serviceName, service.name);
  assert.equal(receipt.budget, job.budget);
  assert.equal(receipt.preferredTime, job.preferredTime);
  await put(path, customer, { ...job, description: 'Another job' }, 409);
  const second = await put(mine + '/' + randomUUID(), customer, { ...job, budget: null, preferredTime: null });
  assert.equal(second.budget, null);
  for (const [path, token] of [[mine, customer], [incoming, provider]]) {
    const firstPage = await request(path + '?limit=1', { token });
    assert.equal(firstPage.items[0].id, second.id);
    assert.equal(firstPage.items[0].description, undefined);
    const lastPage = await request(path + '?limit=1&before=' + firstPage.nextCursor, { token });
    assert.deepEqual(lastPage.items.map(row => row.id), [receipt.id]);
    assert.equal(lastPage.nextCursor, null);
    assert.deepEqual(await request(path + '/' + receipt.id, { token }), receipt);
    await request(path + '/' + receipt.id, { token: stranger, expected: 404 });
  }
  await request(incoming + '/' + receipt.id, { token: customer, expected: 404 });
  await request(mine + '/' + receipt.id, { token: provider, expected: 404 });

  await put(ownerPath, provider, { ...profile, name: 'New provider name', services: [profile.services[1]] });
  await put(mine + '/' + randomUUID(), customer, job, 404);
  assert.deepEqual(await request(incoming + '/' + receipt.id, { token: provider }), receipt);
  assert.deepEqual(await put(path, customer, job), receipt);
});
