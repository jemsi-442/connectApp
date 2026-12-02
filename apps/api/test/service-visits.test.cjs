const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { member, request } = require('./http.cjs');

test('participants propose, counter and confirm one specific visit revision over HTTP', async t => {
  const [provider, customer, stranger] = await Promise.all([member(), member(), member()]);
  const put = (path, token, body, expected = 200) => request(path, { method: 'PUT', token, body, expected });
  const providerProfile = await put('/me', provider, { displayName: 'Service provider' });
  const customerProfile = await put('/me', customer, { displayName: 'Customer' });
  const service = { key: randomUUID(), name: 'Wi-Fi setup', startingPrice: '45000' };
  const profile = { name: 'Home Tech', market: 'TZ', category: 'TECHNICIAN', description: 'Home networks',
    available: true, areas: [randomUUID()], services: [service] };
  const { id: providerId } = await put('/me/services/provider', provider, profile);
  t.after(() => put('/me/services/provider', provider, { ...profile, available: false }));
  const submit = () => put('/me/services/requests/' + randomUUID(), customer, { providerId, market: 'TZ',
    serviceKey: service.key, expectedStartingPrice: service.startingPrice, currency: 'TZS', area: profile.areas[0],
    title: 'Wi-Fi setup', description: 'Please set up our router.' });
  const [first, second, third] = await Promise.all([submit(), submit(), submit()]);
  const thread = id => '/me/services/conversations/' + id;
  const visits = id => thread(id) + '/visit-proposals/';
  const path = visits(first.id);
  const read = () => request(thread(first.id), { token: customer });
  const inbox = '/me/services/visits/pending';
  const awaiting = (token, query = '') => request(inbox + query, { token });
  const empty = { items: [], nextCursor: null };
  await request(inbox, { expected: 401 });
  assert.deepEqual(await awaiting(customer), empty);
  assert.deepEqual((await read()).request.visitProposals, []);
  const future = new Date(Date.now() + 7 * 86400000);
  future.setUTCHours(7, 0, 0, 0);
  const proposal = { startsAt: future.toISOString(), timeZone: 'Africa/Dar_es_Salaam' };
  const counter = { ...proposal, startsAt: new Date(+future + 14400000).toISOString(), note: 'After lunch works.' };
  await put(path + '1', undefined, proposal, 401);
  await put(path + '1', stranger, proposal, 404);
  await put(path + '1', customer, proposal, 409);
  await put(path + '3', provider, proposal, 409);
  for (const change of [{ startsAt: '2031-02-30T07:00:00Z' }, { startsAt: '2031-12-01T07:00:00' },
    { timeZone: 'Africa/Unknown' }, { note: 'x'.repeat(501) }]) {
    await put(path + '1', provider, { ...proposal, ...change }, 400);
  }
  await put(path + '1', provider, { ...proposal, startsAt: '2001-01-01T00:00:00Z' }, 409);
  const [initial, retry] = await Promise.all([put(path + '1', provider, proposal),
    put(path + '1', provider, { ...proposal, startsAt: proposal.startsAt.replace('.000Z', 'Z') })]);
  assert.deepEqual(retry, initial);
  assert.equal(initial.proposedBy, 'PROVIDER');
  assert.equal(initial.startsAt, proposal.startsAt);
  assert.equal(initial.timeZone, proposal.timeZone);
  assert.equal((await read()).request.status, 'AWAITING_CUSTOMER');
  const expectedProposal = { requestId: first.id, area: first.area, title: first.title, providerName: first.providerName,
    serviceName: first.serviceName, member: providerProfile, viewerRole: 'CUSTOMER', revision: 1,
    ...proposal, note: null, canConfirm: true };
  assert.deepEqual(await awaiting(customer), { items: [expectedProposal], nextCursor: null });
  assert.deepEqual(await awaiting(provider), empty);
  assert.deepEqual(await awaiting(stranger), empty);
  await put(path + '1/confirmation', provider, {}, 409);
  await put(path + '1/confirmation', stranger, {}, 404);
  await put(path + '1', provider, counter, 409);
  await put(path + '2', customer, { ...counter, timeZone: 'UTC' }, 409);
  const alternative = await put(path + '2', customer, counter);
  assert.equal(alternative.proposedBy, 'CUSTOMER');
  assert.equal(alternative.note, counter.note);
  const pending = (await read()).request;
  assert.equal(pending.status, 'AWAITING_PROVIDER');
  assert.deepEqual(pending.visitProposals, [alternative, initial]);
  assert.deepEqual(await awaiting(customer), empty);
  const counterItem = { ...expectedProposal, ...counter, revision: 2, member: customerProfile, viewerRole: 'PROVIDER' };
  assert.deepEqual(await awaiting(provider), { items: [counterItem], nextCursor: null });
  const block = '/me/blocks/' + providerProfile.memberId;
  await put(block, customer, {});
  assert.deepEqual(await awaiting(provider), empty);
  await request(block, { method: 'DELETE', token: customer, expected: 204 });
  assert.deepEqual((await awaiting(provider)).items, [counterItem]);
  assert.deepEqual(await put(path + '1', provider, proposal), initial);
  await put(path + '1/confirmation', customer, {}, 409);
  await put(path + '2/confirmation', customer, {}, 409);
  const acceptance = { note: 'See you after lunch.' };
  const [confirmed, replay] = await Promise.all([put(path + '2/confirmation', provider, acceptance),
    put(path + '2/confirmation', provider, acceptance)]);
  assert.deepEqual(confirmed, replay);
  assert.ok(confirmed.confirmedAt);
  assert.equal(confirmed.confirmationNote, acceptance.note);
  assert.equal(confirmed.startsAt, counter.startsAt);
  await put(path + '2/confirmation', provider, { note: 'Edited reply' }, 409);
  await put(path + '3', provider, proposal, 409);
  const final = (await read()).request;
  assert.equal(final.status, 'VISIT_CONFIRMED');
  assert.deepEqual(final.visitProposals, [confirmed, initial]);
  assert.deepEqual(await awaiting(provider), empty);
  for (const [base, token] of [['requests', customer], ['incoming-requests', provider]]) {
    const receipt = await request('/me/services/' + base + '/' + first.id, { token });
    assert.equal(receipt.status, 'VISIT_CONFIRMED');
  }

  await put(visits(second.id) + '1', provider, proposal);
  const direct = await put(visits(second.id) + '1/confirmation', customer, {});
  assert.ok(direct.confirmedAt);
  assert.equal(direct.startsAt, proposal.startsAt);

  await put(visits(third.id) + '1', provider, proposal);
  const fourth = await submit();
  await put(visits(fourth.id) + '1', provider, proposal);
  await put(visits(fourth.id) + '2', provider, { ...proposal, note: 'Please use the main entrance.' });
  const pendingHead = await awaiting(customer, '?limit=1');
  assert.deepEqual(pendingHead.items.map(item => item.requestId), [fourth.id]);
  assert.equal(pendingHead.items[0].revision, 2);
  assert.equal(pendingHead.items[0].note, 'Please use the main entrance.');
  assert.equal(pendingHead.nextCursor, fourth.id);
  const pendingTail = await awaiting(customer, '?before=' + pendingHead.nextCursor);
  assert.deepEqual(pendingTail.items.map(item => item.requestId), [third.id]);
  assert.equal(pendingTail.nextCursor, null);
  await request(inbox + '?limit=0', { token: customer, expected: 400 });
  await put(visits(fourth.id) + '2/confirmation', customer, {});
  const upcoming = '/me/services/visits/upcoming';
  await request(upcoming, { expected: 401 });
  assert.deepEqual(await request(upcoming, { token: stranger }), { items: [], nextCursor: null });
  const schedule = await request(upcoming, { token: customer });
  const expected = [second, fourth, first].map(job => ({
    requestId: job.id, revision: job.id === second.id ? 1 : 2,
    startsAt: job.id === first.id ? counter.startsAt : proposal.startsAt, timeZone: proposal.timeZone,
    area: job.area, title: job.title, serviceName: job.serviceName, providerName: job.providerName,
    viewerRole: 'CUSTOMER', member: providerProfile,
  }));
  assert.deepEqual(schedule, { items: expected, nextCursor: null });
  assert.deepEqual((await request(upcoming, { token: provider })).items,
    expected.map(visit => ({ ...visit, viewerRole: 'PROVIDER', member: customerProfile })));
  const head = await request(upcoming + '?limit=1', { token: customer });
  assert.deepEqual(head.items, expected.slice(0, 1));
  const tail = await request(upcoming + '?after=' + encodeURIComponent(head.nextCursor), { token: customer });
  assert.deepEqual(tail, { items: expected.slice(1), nextCursor: null });
  for (const invalid of ['after=oops', 'after=2030-02-30T07:00:00Z~1', 'limit=0']) {
    await request(upcoming + '?' + invalid, { token: customer, expected: 400 });
  }
  const [accept, revise] = await Promise.all([
    put(visits(third.id) + '1/confirmation', customer, {}, [200, 409]),
    put(visits(third.id) + '2', customer, counter, [200, 409]),
  ]);
  assert.equal([accept, revise].filter(result => result.statusCode === 409).length, 1);
  const state = (await request(thread(third.id), { token: provider })).request;
  if (accept.confirmedAt) {
    assert.equal(state.status, 'VISIT_CONFIRMED');
    assert.deepEqual(state.visitProposals, [accept]);
  } else {
    assert.equal(state.status, 'AWAITING_PROVIDER');
    assert.deepEqual(state.visitProposals[0], revise);
    assert.equal(state.visitProposals[1].confirmedAt, null);
  }
});
