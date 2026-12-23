const { test, before, after } = require('node:test');
const assert = require('node:assert');
const { pool, tokens, uids, call, addStaff, addFaculty, start, stop } = require('./helpers/setup');

// Next year, so an approved leave can still be cancelled
const year = new Date().getFullYear() + 1;
const day = (monthAndDay) => `${year}-${monthAndDay}`;

const act = (name, id, action) => call('PATCH', `/leaves/${id}/${action}`, tokens[name]);
const apply = async (from, to, leaveTypeId = 'earned') => {
  const result = await call('POST', '/leaves', tokens.teacher, {
    leaveTypeId,
    startDate: day(from),
    endDate: day(to),
    reason: 'Family work',
  });
  return result.data.id;
};
const setDays = (type, defaultDays) => call('PUT', `/leave-types/${type}`, tokens.admin, { defaultDays });

// [total, used, pending, remaining] as the API shows it
async function numbers(id) {
  const { data } = await call('GET', `/leaves/${id}`, tokens.teacher);
  const { total, used, pending, remaining } = data.balance;
  return [total, used, pending, remaining];
}

before(async () => {
  await start();
  await addStaff('admin', 'admin', null);
  await addStaff('registrar', 'registrar', null);
  await addStaff('head', 'department_head', 'dept_cse');
  await addFaculty('teacher', 'dept_cse');
  await call('PATCH', `/users/${uids.teacher}/approve`, tokens.admin);
  await setDays('earned', 20);
});
after(async () => {
  await setDays('earned', 30);
  await setDays('duty', 14);
  await stop();
});

test('20 total and 5 used: a 3-day leave takes days only at the final approval', async () => {
  const old = await apply('02-01', '02-05');
  await act('head', old, 'forward');
  await act('registrar', old, 'approve');

  const id = await apply('03-01', '03-03');
  assert.deepEqual(await numbers(id), [20, 5, 3, 15]);

  await act('head', id, 'forward');
  assert.deepEqual(await numbers(id), [20, 5, 3, 15]);

  const approved = await act('registrar', id, 'approve');
  assert.equal(approved.data.balance.remaining, 12);
  assert.deepEqual([approved.data.requestedDays, approved.data.finalDays], [3, 3]);
  assert.ok(approved.data.finalApprovedAt);

  assert.equal((await act('registrar', id, 'approve')).status, 409);
  assert.deepEqual(await numbers(id), [20, 8, 0, 12]);

  await act('teacher', id, 'cancel');
  assert.deepEqual(await numbers(id), [20, 5, 0, 15]);
});

test('a rejected leave takes no days', async () => {
  const id = await apply('04-01', '04-03');
  await act('head', id, 'forward');
  await act('registrar', id, 'reject');
  assert.deepEqual(await numbers(id), [20, 5, 0, 15]);
});

test('head and registrar see the balance of the applicant', async () => {
  const id = await apply('05-01', '05-02');
  assert.equal((await call('GET', `/leaves/${id}`, tokens.head)).data.balance.remaining, 15);
  await act('head', id, 'forward');
  assert.equal((await call('GET', `/leaves/${id}`, tokens.registrar)).data.balance.remaining, 15);
});

test('new yearly days change the total, never the used days', async () => {
  const id = await apply('06-01', '06-04', 'duty');
  await act('head', id, 'forward');
  await act('registrar', id, 'approve');
  assert.deepEqual(await numbers(id), [14, 4, 0, 10]);

  await setDays('duty', 20);
  assert.deepEqual(await numbers(id), [20, 4, 0, 16]);

  const tooFew = await setDays('duty', 3);
  assert.equal(tooFew.status, 409);
  assert.equal(tooFew.error, 'A faculty member has already used 4 days of this leave.');
  assert.deepEqual(await numbers(id), [20, 4, 0, 16]);

  const { data: types } = await call('GET', '/leave-types', tokens.admin);
  assert.equal(types.find((type) => type.id === 'duty').defaultDays, 20);
});

test('changing the yearly days during approvals loses nothing', async () => {
  const ids = [];
  for (const month of ['07', '08', '09']) ids.push(await apply(`${month}-01`, `${month}-02`, 'duty'));
  await Promise.all(ids.map((id) => act('head', id, 'forward')));

  const results = await Promise.all([
    ...ids.map((id) => act('registrar', id, 'approve')),
    ...[21, 22, 23].map((days) => setDays('duty', days)),
  ]);
  assert.deepEqual(results.map((result) => result.status), [200, 200, 200, 200, 200, 200]);
  const [total, used, pending, remaining] = await numbers(ids[0]);
  assert.deepEqual([used, pending, remaining], [10, 0, total - 10]);
});

test('balance, leaves and history always agree', async () => {
  const [rows] = await pool.query(
    `SELECT b.total_days - b.used_days AS remaining, b.used_days AS used,
            (SELECT COALESCE(SUM(l.deducted_days), 0) FROM leave_requests l
             WHERE l.user_id = b.user_id AND l.leave_type_id = b.leave_type_id
               AND l.status = 'approved' AND YEAR(l.start_date) = b.year) AS taken,
            (SELECT h.new_balance FROM balance_history h
             WHERE h.user_id = b.user_id AND h.leave_type_id = b.leave_type_id
             ORDER BY h.id DESC LIMIT 1) AS lastBalance
     FROM leave_balances b
     WHERE b.year = ? AND b.leave_type_id IN ('earned', 'duty')`,
    [year]
  );
  assert.equal(rows.length, 2);
  for (const row of rows) {
    assert.equal(Number(row.taken), row.used);
    assert.equal(row.lastBalance, row.remaining);
  }

  const [history] = await pool.query('SELECT * FROM balance_history');
  for (const row of history) {
    assert.equal(row.previous_balance - row.deducted_days + row.restored_days, row.new_balance);
  }
});
