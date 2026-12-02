// Run against a disposable database shared with the API and the notification worker.
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { setTimeout: delay } = require('node:timers/promises');
const { PrismaClient } = require('@prisma/client');
const { member, request } = require('../http.cjs');

test('a delayed lower-ID notification survives a bulk read from an older inbox snapshot', async t => {
  const db = new PrismaClient();
  t.after(() => db.$disconnect());
  async function account() {
    const token = await member();
    const profile = await request('/me', { method: 'PUT', token, body: { displayName: 'Delivery fixture' } });
    const { firebaseUid } = await db.profile.findUniqueOrThrow({ where: { memberId: profile.memberId }, select: { firebaseUid: true } });
    return { token, firebaseUid };
  }
  const [sender, recipient] = await Promise.all([account(), account()]);
  const list = (suffix = '') => request('/me/notifications' + suffix, { token: recipient.token });
  const mark = (id, expected = 204) => request('/me/notifications/' + id + '/read-through', { method: 'PUT', token: recipient.token, expected });
  function enqueue(client) {
    return client.directMessage.create({ data: { senderUid: sender.firebaseUid, recipientUid: recipient.firebaseUid,
      clientKey: randomUUID(), text: 'Delivery order test',
      notification: { create: { recipientUid: recipient.firebaseUid, type: 'FRIENDS_MESSAGE_RECEIVED' } },
    }, select: { notification: { select: { id: true } } } });
  }
  async function waitFor(count) {
    const deadline = Date.now() + 15000;
    while (true) {
      const inbox = await list();
      if (inbox.items.length === count) return inbox;
      assert.ok(Date.now() < deadline, 'Timed out waiting for notification deliveries.');
      await delay(150);
    }
  }

  // Allocate the lower ID but keep it invisible to the worker until the second send is delivered.
  const { earlyId, boundary } = await db.$transaction(async tx => {
    const slow = await enqueue(tx);
    const fast = await enqueue(db);
    const first = await waitFor(1);
    assert.equal(first.readThroughId, fast.notification.id);
    await mark(slow.notification.id, 404);
    return { earlyId: slow.notification.id, boundary: first.readThroughId };
  }, { timeout: 25000 });

  const both = await waitFor(2);
  assert.ok(earlyId < boundary);
  assert.equal(both.readThroughId, earlyId);
  assert.deepEqual(both.items.map(n => n.id), [boundary, earlyId]);
  await mark(boundary);
  await mark(boundary);
  const unread = await list('?unread=true');
  assert.deepEqual(unread.items.map(n => n.id), [earlyId]);
  assert.equal(unread.unreadCount, 1);
  await mark(unread.readThroughId);
  assert.equal((await list()).unreadCount, 0);
});
