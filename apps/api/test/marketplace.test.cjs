const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');

const { request, member } = require('./http.cjs');

test('API process and market table are ready', async () => {
  assert.deepEqual(await request('/health/live'), { status: 'alive' });
  assert.deepEqual(await request('/health/ready'), { status: 'ready' });
  const markets = await request('/markets');
  assert.ok(markets.some(market => market.countryCode === 'TZ' && market.currency === 'TZS'));
});

test('listing ownership, retry, publication and withdrawal over HTTP', async t => {
  await request('/me/assets', { expected: 401 });
  const [owner, other] = await Promise.all([member(), member()]);
  const key = randomUUID();
  const path = `/me/assets/${key}`;
  const body = {
    market: 'TZ', area: 'Mikocheni', category: 'ROOM', terms: 'MONTHLY_RENT',
    status: 'DRAFT', title: `Garden room ${key}`, description: 'Private balcony.', price: '350000',
  };
  const search = `/assets?market=TZ&q=${key}`;
  const save = changes => request(path, { method: 'PUT', token: owner, body: { ...body, ...changes } });
  await request(path, { method: 'PUT', token: owner, body, expected: 409 });
  for (const token of [owner, other]) {
    await request('/me', { method: 'PUT', token, body: { displayName: 'API test member' } });
  }
  t.after(() => request(path, { method: 'DELETE', token: owner, expected: 204 }));
  const [draft, retry] = await Promise.all([save(), save()]);
  assert.equal(retry.id, draft.id);
  assert.equal(draft.currency, 'TZS');
  assert.equal(draft.price, body.price);
  assert.deepEqual((await request(search)).items, []);
  await request(`/assets/${draft.id}`, { expected: 404 });
  assert.deepEqual((await request('/me/assets', { token: other })).items, []);

  // The same client key in another account cannot address the owner's listing.
  await request(path, { method: 'DELETE', token: other, expected: 204 });
  const mine = await request('/me/assets', { token: owner });
  assert.deepEqual(mine.items.map(item => item.id), [draft.id]);
  assert.equal(mine.items[0].status, 'DRAFT');

  await save({ status: 'PUBLISHED' });
  const detail = await request(`/assets/${draft.id}`);
  assert.equal(detail.title, body.title);
  for (const field of ['clientKey', 'ownerUid', 'status']) assert.ok(!(field in detail));
  assert.deepEqual((await request(search)).items.map(item => item.id), [draft.id]);
  await save({ status: 'DRAFT' });
  await request(`/assets/${draft.id}`, { expected: 404 });
  assert.deepEqual((await request(search)).items, []);
});

test('expanded asset categories are accepted and browsable', async t => {
  const token = await member();
  await request('/me', { method: 'PUT', token, body: { displayName: 'Category test member' } });
  const categories = ['ELECTRONICS', 'FURNITURE', 'EQUIPMENT', 'OTHER'];
  const listings = [];
  t.after(() => Promise.all(listings.map(({ path }) =>
    request(path, { method: 'DELETE', token, expected: 204 }))));

  for (const category of categories) {
    const key = randomUUID();
    const path = `/me/assets/${key}`;
    const title = `${category} test listing ${key}`;
    listings.push({ path });
    const saved = await request(path, {
      method: 'PUT', token,
      body: {
        market: 'TZ', area: 'Category test', category, terms: 'SALE',
        status: 'PUBLISHED', title, description: 'Category API test.', price: '10',
      },
    });
    assert.equal(saved.category, category);
    assert.deepEqual((await request(`/assets?market=TZ&category=${category}&q=${key}`))
      .items.map(row => row.id), [saved.id]);
  }

  const invalidPath = `/me/assets/${randomUUID()}`;
  await request(invalidPath, {
    method: 'PUT', token, expected: 400,
    body: {
      market: 'TZ', area: 'Category test', category: 'REAL_ESTATE', terms: 'SALE',
      status: 'DRAFT', title: 'Invalid stored alias', description: 'Must not store alias.', price: '10',
    },
  });
});

test('nearby results use geodesic distance, visibility and stable cursor ties', async t => {
  const token = await member();
  await request('/me', { method: 'PUT', token, body: { displayName: 'Nearby test member' } });
  const tag = randomUUID();
  const base = { market: 'TZ', area: 'Test_zone', category: 'ROOM', terms: 'MONTHLY_RENT',
    status: 'PUBLISHED', title: tag, description: 'Nearby test', price: '350000' };
  async function listing(changes) {
    const path = `/me/assets/${randomUUID()}`;
    t.after(() => request(path, { method: 'DELETE', token, expected: 204 }));
    const save = edits => request(path, { method: 'PUT', token, body: { ...base, ...edits } });
    return { saved: await save(changes), save };
  }
  const origin = '/assets/nearby?market=TZ&latitude=-6.8&longitude=39.2';
  const search = origin + '&radiusKm=2&q=' + tag;
  const pin = { latitude: '-6.80002', longitude: '39.20003' };
  const first = await listing(pin);
  const second = await listing(pin);
  const middle = await listing({ latitude: -6.79, longitude: 39.2 });
  await listing({ latitude: -6.77, longitude: 39.2 });
  await listing({ ...pin, status: 'DRAFT' });
  await listing({});
  assert.equal(first.saved.latitude, -6.8);
  assert.equal(first.saved.longitude, 39.2);
  const page1 = await request(search + '&limit=1');
  assert.deepEqual(page1.items.map(row => row.id), [first.saved.id]);
  assert.equal(page1.items[0].distanceMeters, 0);
  assert.equal(page1.items[0].price, '350000');
  assert.equal(page1.items[0].owner.displayName, 'Nearby test member');
  for (const key of ['latitude', 'longitude', 'location', 'ownerUid', 'clientKey']) {
    assert.ok(!(key in page1.items[0]));
  }
  const page2 = await request(search + '&limit=2&after=' + encodeURIComponent(page1.nextCursor));
  assert.deepEqual(page2.items.map(row => row.id), [second.saved.id, middle.saved.id]);
  assert.equal(page2.nextCursor, null);
  assert.ok(page2.items[1].distanceMeters > 1000 && page2.items[1].distanceMeters < 1200);
  assert.deepEqual((await request(search.replace('market=TZ', 'market=KE'))).items, []);
  assert.deepEqual((await request(search + '&category=CAR')).items, []);
  assert.equal((await request(search + '&category=REAL_ESTATE')).items.length, 3);
  assert.equal((await request(search + '&category=REAL_ESTATE&area=test%25')).items.length, 0);
  assert.deepEqual((await request(search + '&terms=SALE')).items, []);
  assert.equal((await request(search + '&area=test_zone')).items.length, 3);
  assert.deepEqual((await request(search + '&area=test%25')).items, []);
  assert.equal((await request('/assets?market=TZ&area=Test_zone&q=' + tag)).items.length, 5);
  assert.equal((await request('/assets?market=TZ&area=Test%25')).items.length, 0);

  assert.equal((await first.save({ title: 'Updated ' + tag })).latitude, -6.8);
  assert.equal((await first.save({ clearLocation: true })).latitude, null);
  assert.equal((await second.save({ area: 'New area' })).longitude, null);
  assert.deepEqual((await request(search)).items.map(row => row.id), [middle.saved.id]);
  await middle.save({ latitude: 0, longitude: -179.999 });
  const across = await request('/assets/nearby?market=TZ&latitude=0&longitude=179.999&radiusKm=1&q=' + tag);
  assert.deepEqual(across.items.map(row => row.id), [middle.saved.id]);
  assert.ok(across.items[0].distanceMeters > 200 && across.items[0].distanceMeters < 240);
});

test('location input errors return 400 and leave the listing intact', async t => {
  for (const query of ['latitude=0', 'latitude=&longitude=0', 'latitude=91&longitude=0',
    'latitude=0&longitude=-181', 'latitude=0&longitude=0&radiusKm=0',
    'latitude=0&longitude=0&radiusKm=101', 'latitude=0&longitude=0&after=bad']) {
    await request('/assets/nearby?market=TZ&' + query, { expected: 400 });
  }
  const token = await member();
  await request('/me', { method: 'PUT', token, body: { displayName: 'Pin test member' } });
  const path = '/me/assets/' + randomUUID();
  t.after(() => request(path, { method: 'DELETE', token, expected: 204 }));
  const body = { market: 'TZ', area: 'Test', category: 'CAR', terms: 'SALE', status: 'DRAFT',
    title: 'Pin test', description: 'Pin test car', price: '100' };
  await request(path, { method: 'PUT', token, body: { ...body, latitude: 0, longitude: 0 } });
  for (const changes of [{ latitude: 1 }, { latitude: true, longitude: 1 }, { clearLocation: true, longitude: 1 }]) {
    await request(path, { method: 'PUT', token, body: { ...body, ...changes }, expected: 400 });
  }
  const { items } = await request('/me/assets', { token });
  assert.equal(items[0].latitude, 0);
  assert.equal(items[0].longitude, 0);
});
