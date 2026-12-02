const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { setTimeout: delay } = require('node:timers/promises');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

test('complete visits and publish verified customer reviews with provider-wide rating filters', async t => {
  const [provider, customer, outsider] = await Promise.all([member(), member(), member()]);
  const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });
  await put('/me', provider, { displayName: 'The provider' });
  const buyerProfile = await put('/me', customer, { displayName: 'Test reviewer' });
  const option = { key: randomUUID(), name: 'Router setup', startingPrice: '50000' };
  const area = randomUUID();
  const profile = { name: 'Tech', market: 'TZ', description: 'Networks', category: 'TECHNICIAN',
    available: true, areas: [area], services: [option] };
  const { id: providerId } = await put('/me/services/provider', provider, profile);
  const pause = () => put('/me/services/provider', provider, { ...profile, available: false });
  t.after(pause);
  const filter = '?market=TZ&area=' + area;
  const publicProfile = '/services/providers/' + providerId;
  const publicReviews = publicProfile + '/reviews';
  const empty = { average: null, count: 0, distribution: [0, 0, 0, 0, 0] };
  assert.deepEqual((await request(publicReviews + filter)).ratings, empty);
  const submit = () => put('/me/services/requests/' + randomUUID(), customer, { providerId, market: 'TZ', area,
    serviceKey: option.key, currency: 'TZS', expectedStartingPrice: option.startingPrice,
    title: 'New router', description: 'Private job description.' });
  const [a, b, unanswered] = await Promise.all([submit(), submit(), submit()]);
  const complete = id => '/me/services/incoming-requests/' + id + '/completion';
  const review = id => '/me/services/requests/' + id + '/review';
  const summary = { workSummary: 'Installed the new router.' };
  const feedback = { rating: 4, comment: 'The signal is strong.' };
  await put(complete(a.id), undefined, summary, 401);
  await put(complete(a.id), customer, summary, 404);
  await put(complete(a.id), outsider, summary, 404);
  await put(complete(a.id), provider, summary, 409);
  await put(review(a.id), customer, feedback, 409);
  await put(review(a.id), provider, feedback, 404);
  await put(review(a.id), outsider, feedback, 404);
  const startsAt = new Date(Date.now() + 5000);
  await put('/me/services/conversations/' + unanswered.id + '/visit-proposals/1', provider,
    { startsAt: startsAt.toISOString(), timeZone: 'Africa/Dar_es_Salaam' });
  for (const { id } of [a, b]) {
    const proposal = '/me/services/conversations/' + id + '/visit-proposals/1';
    await put(proposal, provider, { startsAt: startsAt.toISOString(), timeZone: 'Africa/Dar_es_Salaam' });
    await put(proposal + '/confirmation', customer, {});
  }
  await put(complete(a.id), provider, summary, 409);
  await delay(Math.max(0, startsAt.getTime() - Date.now()) + 50);
  assert.deepEqual(await request('/me/services/visits/upcoming', { token: provider }), { items: [], nextCursor: null });
  const pending = await request('/me/services/visits/pending', { token: customer });
  assert.deepEqual(pending.items.map(item => [item.requestId, item.canConfirm]), [[unanswered.id, false]]);
  const [done, repeat] = await Promise.all([put(complete(a.id), provider, summary), put(complete(a.id), provider, summary)]);
  assert.deepEqual(done, repeat);
  assert.equal(done.status, 'COMPLETED');
  assert.ok(Date.parse(done.completedAt) >= +startsAt);
  await put(complete(a.id), provider, { workSummary: 'Changed.' }, 409);
  await put(complete(b.id), provider, summary);
  for (const rating of [0, 6, '4', 4.5]) await put(review(a.id), customer, { rating }, 400);
  const [saved, replay] = await Promise.all([put(review(a.id), customer, feedback), put(review(a.id), customer, feedback)]);
  assert.deepEqual(saved, replay);
  await put(review(a.id), customer, { rating: 1 }, 409);
  await put('/me/blocks/' + buyerProfile.memberId, provider, {});
  const other = await put(review(b.id), customer, { rating: 5 });
  assert.equal(other.comment, null);
  const receipt = await request('/me/services/requests/' + a.id, { token: customer });
  assert.equal(receipt.workSummary, summary.workSummary);
  assert.deepEqual(receipt.review, saved);
  const conversation = await request('/me/services/conversations/' + a.id, { token: provider });
  assert.deepEqual(conversation.request.review, saved);
  const totals = { average: 4.5, count: 2, distribution: [0, 0, 0, 1, 1] };
  assert.deepEqual((await request(publicProfile + filter)).ratings, totals);
  assert.deepEqual((await request('/services/providers' + filter)).items[0].ratings, totals);
  const filtered = await request(publicReviews + filter + '&rating=4');
  assert.deepEqual(filtered.ratings, totals);
  const publicEntry = { ...saved, serviceName: option.name, authorName: 'Test reviewer' };
  assert.deepEqual(filtered.items, [publicEntry]);
  assert.deepEqual(await request(publicReviews + '/' + saved.id + filter), publicEntry);
  const firstPage = await request(publicReviews + filter + '&limit=1');
  assert.equal(firstPage.items[0].id, other.id);
  const lastPage = await request(publicReviews + filter + '&limit=1&before=' + firstPage.nextCursor);
  assert.deepEqual(lastPage.items, [publicEntry]);
  assert.equal(lastPage.nextCursor, null);
  await request(publicReviews + filter + '&rating=6', { expected: 400 });
  await request(publicReviews + '?market=TZ&area=Elsewhere', { expected: 404 });
  await pause();
  await request(publicReviews + filter, { expected: 404 });
  await request(publicReviews + '/' + saved.id + filter, { expected: 404 });
  assert.deepEqual((await request('/me/services/requests/' + a.id, { token: customer })).review, saved);
});
