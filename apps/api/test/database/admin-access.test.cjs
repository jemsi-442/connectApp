// Run against the development Auth Emulator and a migrated test database.
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { test } = require('node:test');
const { NestFactory } = require('@nestjs/core');
const { getAuth } = require('firebase-admin/auth');
const { deleteApp } = require('firebase-admin/app');
const { AppModule } = require('../../dist/main');
const { Database } = require('../../dist/database');

test('admin access is enforced, changes take effect on existing sessions and retries record one audit entry', async t => {
  assert.ok(process.env.FIREBASE_AUTH_EMULATOR_HOST && process.env.FIREBASE_PROJECT_ID?.startsWith('demo-'));
  const actorUid = randomUUID();
  process.env.ADMIN_FIREBASE_UIDS = actorUid;
  const app = await NestFactory.create(AppModule, { logger: false });
  await app.listen(0, '127.0.0.1');
  const base = await app.getUrl();
  const db = app.get(Database);
  const auth = getAuth();
  const subjectUid = randomUUID();
  const fixtureName = 'Test market ' + randomUUID();
  t.after(async () => {
    try {
      await db.adminAction.deleteMany({ where: { actorUid } });
      await db.market.deleteMany({ where: { name: fixtureName } });
      await db.profile.deleteMany({ where: { firebaseUid: { in: [actorUid, subjectUid] } } });
      await auth.deleteUsers([actorUid, subjectUid]);
    } finally {
      await app.close();
      await deleteApp(auth.app);
    }
  });

  async function signIn(uid, legacyModerator = false) {
    const email = uid + '@example.test', password = randomUUID();
    await auth.createUser({ uid, email, password });
    if (legacyModerator) await auth.setCustomUserClaims(uid, { moderator: true });
    const url = 'http://' + process.env.FIREBASE_AUTH_EMULATOR_HOST + '/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-key';
    const response = await fetch(url, { method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password, returnSecureToken: true }) });
    assert.equal(response.status, 200);
    return (await response.json()).idToken;
  }

  async function call(path, token, body, expected = 200) {
    const headers = { 'Content-Type': 'application/json' };
    if (token) headers.Authorization = 'Bearer ' + token;
    const response = await fetch(base + path, { method: body === undefined ? 'GET' : 'PUT', headers, body: JSON.stringify(body) });
    assert.equal(response.status, expected, path);
    return response.json();
  }

  const admin = await signIn(actorUid);
  const subject = await signIn(subjectUid, true);
  const owner = await call('/me', admin, {});
  const member = await call('/me', subject, { admin: true });
  const path = '/admin/members/' + member.memberId;
  await call('/admin/audit', undefined, undefined, 401);
  await call('/admin/audit', subject, undefined, 403);
  assert.deepEqual(await call('/me/access', subject), { admin: false, moderator: true });
  await call('/admin/members/' + owner.memberId + '/suspension', admin, { enabled: true }, 403);
  await call(path + '/suspension', admin, { enabled: 'true' }, 400);
  const updates = [1, 2].map(() => call(path + '/moderator', admin, { enabled: false }));
  const [first, retry] = await Promise.all(updates);
  assert.deepEqual(first, retry);
  assert.equal(first.moderatorOverride, false);
  await call('/moderation/reports', subject, undefined, 403);
  await call(path + '/moderator', admin, { enabled: true });
  await call('/moderation/reports', subject);
  await call(path + '/suspension', admin, { enabled: true });
  await call('/me', subject, {}, 403);
  await call('/me/access', subject, undefined, 403);
  await call('/moderation/reports', subject, undefined, 403);
  await call(path + '/suspension', admin, { enabled: false });
  await call('/me', subject, {});
  const marketPath = '/admin/markets/XQ';
  const details = { name: fixtureName, currency: 'USD' };
  await call(marketPath, subject, details, 403);
  await Promise.all([call(marketPath, admin, details), call(marketPath, admin, details)]);
  await call(marketPath, admin, { ...details, currency: 'EUR' }, 409);
  assert.ok((await call('/markets')).some(row => row.name === fixtureName && row.currency === 'USD'));
  const entries = (await call('/admin/audit?limit=50', admin)).items.filter(row => row.actorUid === actorUid);
  assert.deepEqual(entries.map(row => [row.action, row.previous, row.enabled]), [
    ['MARKET_ACTIVATION', null, true], ['ACCOUNT_SUSPENSION', true, false], ['ACCOUNT_SUSPENSION', false, true],
    ['MODERATOR_ACCESS', false, true], ['MODERATOR_ACCESS', null, false],
  ]);
  assert.ok(entries.every(row => row.createdAt && (row.target === member.memberId || row.target === 'XQ')));
});
