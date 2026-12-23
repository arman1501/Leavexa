const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert');
const { setTimeout: wait } = require('node:timers/promises');
const { pool, pushes, tokens, uids, call, addStaff, addFaculty, start, stop } = require('./helpers/setup');

const nextYear = new Date().getFullYear() + 1;
const day = (offset) => new Date(Date.now() + offset * 86400000).toISOString().slice(0, 10);

const act = (name, id, action, body) => call('PATCH', `/leaves/${id}/${action}`, tokens[name], body);
const apply = async (startDate, more) =>
  (await call('POST', '/leaves', tokens.nadia, { leaveTypeId: 'casual', startDate, endDate: startDate, reason: 'Work', ...more }))
    .data.id;

// The newest notification of a user
const newest = async (name) => (await call('GET', '/notifications', tokens[name])).data[0];
const count = async (name) => (await call('GET', '/notifications', tokens[name])).data.length;

before(async () => {
  await start();
  await addStaff('admin', 'admin', null);
  await addStaff('registrar', 'registrar', null);
  await addStaff('head', 'department_head', 'dept_cse');
  await addStaff('other-head', 'department_head', 'dept_eee');
  await addFaculty('nadia', 'dept_cse');
  for (const name of ['admin', 'registrar', 'head', 'nadia']) {
    await call('POST', '/notifications/device', tokens[name], { token: `phone-${name}` });
  }
});
beforeEach(() => (pushes.length = 0));
after(stop);

test('admin hears about a registration, the applicant about the approval', async () => {
  assert.equal((await newest('admin')).type, 'registration_new');

  await call('PATCH', `/users/${uids.nadia}/approve`, tokens.admin, { comment: 'Welcome' });
  const { type, body } = await newest('nadia');
  assert.equal(type, 'account_approved');
  assert.match(body, /Comment: Welcome/);

  // This phone was saved while the account was still pending
  await wait(50);
  assert.deepEqual(pushes[0].fids, ['phone-nadia']);
});

test('each step of a leave tells the next person and the applicant', async () => {
  const id = await apply(`${nextYear}-03-01`);
  assert.match((await newest('head')).body, /Test Faculty submitted an application for Casual Leave, 1 day\./);
  assert.equal(await count('other-head'), 0);
  assert.equal(await count('registrar'), 0);

  await act('head', id, 'forward');
  assert.equal((await newest('registrar')).relatedApplicationId, id);
  assert.equal((await newest('nadia')).title, 'Application Forwarded');

  await act('registrar', id, 'approve');
  assert.equal((await newest('nadia')).type, 'leave_approved');

  await act('nadia', id, 'cancel');
  assert.equal((await newest('head')).type, 'leave_cancelled');
  assert.equal((await newest('registrar')).type, 'leave_cancelled');
});

test('the phone gets the text and the id of the leave', async () => {
  const id = await apply(`${nextYear}-03-02`);
  await wait(50);
  const push = pushes.find((item) => item.fids.includes('phone-head'));
  assert.equal(push.notification.title, 'New Leave Request Submitted');
  assert.deepEqual(push.data, { type: 'leave_submitted', relatedApplicationId: String(id) });
  assert.equal(push.android.priority, 'high');
});

test('a rejection shows who rejected it and why', async () => {
  const id = await apply(`${nextYear}-03-03`);
  await act('head', id, 'forward', { comment: 'Fine for me' });
  await act('registrar', id, 'reject', { comment: 'Exam week' });
  assert.match((await newest('nadia')).body, /rejected by the Registrar\. Comment: Exam week/);
});

test('a refused action sends nothing', async () => {
  const id = await apply(`${nextYear}-03-04`);
  await act('head', id, 'forward');
  const before = await count('nadia');
  assert.equal((await act('head', id, 'forward')).status, 409);
  assert.equal(await count('nadia'), before);
});

test('the joining date goes to the Head, the final days to the applicant', async () => {
  const id = await apply(day(-3), { leaveTypeId: 'medical', expectedReturnDate: day(2) });
  assert.match((await newest('head')).body, /about 5 days/);
  await act('nadia', id, 'joining', { joiningDate: day(-1) });
  assert.equal((await newest('head')).type, 'joining_submitted');
  await act('head', id, 'joining/confirm', { joiningDate: day(-1) });
  assert.match((await newest('nadia')).body, /Medical Leave is 2 days\./);
});

test('a phone without the app is forgotten, and a Firebase problem stops nothing', async (t) => {
  await call('POST', '/notifications/device', tokens.head, { token: 'removed-1' });
  await apply(`${nextYear}-03-05`);
  await wait(100);
  const [phones] = await pool.query("SELECT token FROM device_tokens WHERE token LIKE 'removed%'");
  assert.equal(phones.length, 0);

  const log = t.mock.method(console, 'error', () => {});
  const messaging = require('../src/config/messaging');
  t.mock.method(messaging, 'sendEachForMulticast', async () => {
    throw new Error('no internet');
  });
  assert.ok(await apply(`${nextYear}-03-06`));
  await wait(50);
  assert.equal(log.mock.calls[0].arguments[1], 'no internet');
});
