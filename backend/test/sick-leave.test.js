const { test, before, after } = require('node:test');
const assert = require('node:assert');
const { pool, tokens, uids, call, addStaff, addFaculty, start, stop } = require('./helpers/setup');

// Days counted from today, so the tests work on any date
const day = (offset) => new Date(Date.now() + 6 * 3600000 + offset * 86400000).toISOString().slice(0, 10);

const act = (name, id, action, body) => call('PATCH', `/leaves/${id}/${action}`, tokens[name], body);
const submit = (name, id, joiningDate) => act(name, id, 'joining', { joiningDate });
const confirm = (id, joiningDate, name = 'head') => act(name, id, 'joining/confirm', { joiningDate });

async function applySick(name, startDate, expectedReturnDate) {
  const answer = await call('POST', '/leaves', tokens[name], {
    leaveTypeId: 'medical',
    startDate,
    expectedReturnDate,
    reason: 'Fever',
  });
  assert.equal(answer.status, 201, answer.error);
  return answer.data;
}

async function approve(id) {
  assert.equal((await act('head', id, 'forward')).status, 200);
  const answer = await act('registrar', id, 'approve');
  assert.equal(answer.status, 200, answer.error);
  return answer.data;
}

async function medical(name, date) {
  const [[row]] = await pool.query(
    `SELECT total_days AS total, used_days AS used FROM leave_balances b JOIN users u ON u.id = b.user_id
     WHERE u.firebase_uid = ? AND leave_type_id = 'medical' AND year = ?`,
    [uids[name], date.slice(0, 4)]
  );
  return row;
}

async function history(id) {
  const [rows] = await pool.query(
    'SELECT action, deducted_days, restored_days FROM balance_history WHERE request_id = ? ORDER BY id',
    [id]
  );
  return rows.map((row) => [row.action, row.deducted_days, row.restored_days]);
}

const people = ['early', 'late', 'first', 'fixed', 'cancel', 'over', 'many', 'dates', 'pending'];
before(async () => {
  await start();
  await addStaff('admin', 'admin', null);
  await addStaff('registrar', 'registrar', null);
  await addStaff('head', 'department_head', 'dept_cse');
  await addStaff('law-head', 'department_head', 'dept_law');
  for (const name of people) {
    await addFaculty(name, 'dept_cse');
    await call('PATCH', `/users/${uids[name]}/approve`, tokens.admin);
  }
});
after(stop);

test('early return: approval takes nothing, the joining date decides the days', async () => {
  const { id, totalDays } = await applySick('early', day(-6), day(4));
  assert.equal(totalDays, 10);
  const approved = await approve(id);
  assert.equal(approved.finalDays, null);
  assert.equal((await medical('early', day(-6))).used, 0);

  const sent = await submit('early', id, day(0));
  assert.equal(sent.data.joiningDate, day(0));
  assert.equal(sent.data.joiningConfirmedAt, null);
  assert.equal((await medical('early', day(-6))).used, 0);

  const { data } = await confirm(id, day(0));
  assert.equal(data.finalDays, 6);
  assert.equal(data.endDate, day(-1));
  assert.equal(data.expectedReturnDate, day(4));
  assert.ok(data.joiningConfirmedBy);
  assert.equal((await medical('early', day(-6))).used, 6);
  assert.deepEqual(await history(id), [['deduct', 6, 0]]);
});

test('late return: the extra days are counted', async () => {
  const { id } = await applySick('late', day(-9), day(-6));
  await approve(id);
  await submit('late', id, day(0));
  assert.equal((await confirm(id, day(0))).data.finalDays, 9);
  assert.equal((await medical('late', day(-9))).used, 9);
});

test('joining confirmed before the final approval: the registrar triggers the deduction', async () => {
  const { id } = await applySick('first', day(-5), day(-1));
  await submit('first', id, day(-2));
  await confirm(id, day(-2));
  assert.equal((await medical('first', day(-5))).used, 0);
  assert.equal((await approve(id)).finalDays, 3);
  assert.equal((await medical('first', day(-5))).used, 3);
  assert.deepEqual(await history(id), [['deduct', 3, 0]]);
});

test('confirming five times at once deducts once', async () => {
  const { id } = await applySick('many', day(-4), day(0));
  await approve(id);
  await submit('many', id, day(0));
  const answers = await Promise.all([1, 2, 3, 4, 5].map(() => confirm(id, day(0))));
  assert.deepEqual(answers.map((answer) => answer.status).sort(), [200, 409, 409, 409, 409]);
  assert.equal((await submit('many', id, day(-1))).status, 409);
  assert.equal((await medical('many', day(-4))).used, 4);
  assert.equal((await history(id)).length, 1);
});

test('a corrected joining date changes only the difference', async () => {
  const { id } = await applySick('fixed', day(-8), day(0));
  await approve(id);
  await submit('fixed', id, day(0));
  await confirm(id, day(0));
  await confirm(id, day(-3));
  assert.equal((await medical('fixed', day(-8))).used, 5);
  await confirm(id, day(-1));
  assert.equal((await medical('fixed', day(-8))).used, 7);
  assert.deepEqual(await history(id), [
    ['deduct', 8, 0],
    ['adjust', 0, 3],
    ['adjust', 2, 0],
  ]);
});

test('an approved sick leave cancelled before it starts takes no days', async () => {
  const { id } = await applySick('cancel', day(3), day(6));
  await approve(id);
  assert.equal((await submit('cancel', id, day(0))).status, 400);
  assert.equal((await act('cancel', id, 'cancel')).status, 200);
  assert.equal((await medical('cancel', day(3))).used, 0);
  assert.deepEqual(await history(id), []);
  assert.equal((await submit('cancel', id, day(0))).status, 409);
});

test('a return later than the balance takes only the days left, and keeps the real days', async () => {
  const { id } = await applySick('over', day(-20), day(-10));
  await approve(id);
  await submit('over', id, day(0));
  const { data } = await confirm(id, day(0));
  assert.equal(data.finalDays, 20);
  assert.equal(data.deductedDays, 14);
  assert.deepEqual(await medical('over', day(-20)), { total: 14, used: 14 });
  await confirm(id, day(-10));
  assert.equal((await medical('over', day(-20))).used, 10);
});

test('wrong joining dates and wrong people are refused', async () => {
  const { id } = await applySick('dates', day(-3), day(2));
  for (const wrong of [day(-3), day(-4), day(1), 'tomorrow']) {
    assert.equal((await submit('dates', id, wrong)).status, 400);
    assert.equal((await confirm(id, wrong)).status, 400);
  }
  assert.equal((await submit('early', id, day(0))).status, 404);
  assert.equal((await confirm(id, day(0), 'law-head')).status, 404);
  assert.equal((await confirm(id, day(0), 'dates')).status, 403);
  assert.equal((await confirm(id, day(0), 'registrar')).status, 403);

  const casual = await call('POST', '/leaves', tokens.dates, {
    leaveTypeId: 'casual',
    startDate: day(20),
    endDate: day(20),
    reason: 'Family work',
  });
  assert.equal((await submit('dates', casual.data.id, day(0))).status, 400);
  const noReturnDate = { leaveTypeId: 'medical', startDate: day(30), reason: 'Fever' };
  assert.equal((await call('POST', '/leaves', tokens.dates, noReturnDate)).status, 400);
});

test('an approved sick leave stays in pending days until the joining date is confirmed', async () => {
  const read = async () => {
    const { data } = await call('GET', `/balances?year=${day(-5).slice(0, 4)}`, tokens.pending);
    const { total, used, pending, remaining } = data.find((row) => row.leaveTypeId === 'medical');
    return [total, used, pending, remaining];
  };
  const { id } = await applySick('pending', day(-5), day(3));
  await approve(id);
  assert.deepEqual(await read(), [14, 0, 8, 14]);
  await submit('pending', id, day(0));
  await confirm(id, day(0));
  assert.deepEqual(await read(), [14, 5, 0, 9]);
});
