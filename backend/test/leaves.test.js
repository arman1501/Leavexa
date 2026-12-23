const { test, before, after } = require('node:test');
const assert = require('node:assert');
const { pool, tokens, uids, call, addStaff, addFaculty, start, stop } = require('./helpers/setup');

const year = new Date().getFullYear();
const nextYear = year + 1;

const get = (name, path) => call('GET', path, tokens[name]);
const apply = (name, startDate, endDate, more) =>
  call('POST', '/leaves', tokens[name], {
    leaveTypeId: 'casual',
    startDate,
    endDate,
    reason: 'Family work',
    ...more,
  });
const act = (name, id, action, body) => call('PATCH', `/leaves/${id}/${action}`, tokens[name], body);

async function casualDays(name, forYear) {
  const [[row]] = await pool.query(
    `SELECT total_days AS total, used_days AS used FROM leave_balances b JOIN users u ON u.id = b.user_id
     WHERE u.firebase_uid = ? AND leave_type_id = 'casual' AND year = ?`,
    [uids[name], forYear]
  );
  return row;
}

before(async () => {
  await start();
  await addStaff('admin', 'admin', null);
  await addStaff('registrar', 'registrar', null);
  await addStaff('cse-head', 'department_head', 'dept_cse');
  await addStaff('law-head', 'department_head', 'dept_law');
  for (const name of ['cse-1', 'cse-2', 'cse-3']) {
    await addFaculty(name, 'dept_cse');
    await call('PATCH', `/users/${uids[name]}/approve`, tokens.admin);
  }
  await addFaculty('waiting', 'dept_cse');
});
after(stop);

test('only an approved faculty can apply', async () => {
  const dates = [`${nextYear}-03-01`, `${nextYear}-03-02`];
  assert.equal((await call('POST', '/leaves')).status, 401);
  for (const name of ['admin', 'registrar', 'cse-head', 'waiting']) {
    assert.equal((await apply(name, ...dates)).status, 403);
  }
});

test('wrong form values are refused', async () => {
  const day = `${nextYear}-03-01`;
  const wrong = [
    [day, `${nextYear}-02-01`],
    ['01/03/2027', day],
    [`${nextYear}-02-30`, `${nextYear}-03-01`],
    [`${year + 5}-03-01`, `${year + 5}-03-01`],
    [day, day, { reason: '  ' }],
    [day, day, { leaveTypeId: 'none' }],
    [day, `${nextYear}-03-02`, { isHalfDay: true }],
  ];
  for (const form of wrong) assert.equal((await apply('cse-1', ...form)).status, 400);
  assert.equal((await call('POST', '/leaves', tokens['cse-1'])).status, 400);
});

test('a leave goes from faculty to head to registrar, and days are deducted at the end', async () => {
  const sent = await apply('cse-1', `${nextYear}-03-01`, `${nextYear}-03-03`, { totalDays: 1, status: 'approved' });
  assert.equal(sent.status, 201);
  assert.equal(sent.data.totalDays, 3);
  assert.equal(sent.data.status, 'pending');
  assert.equal(sent.data.leaveTypeName, 'Casual Leave');
  const { id } = sent.data;

  assert.equal((await act('registrar', id, 'approve')).status, 409);
  assert.equal((await act('law-head', id, 'forward')).status, 404);
  assert.equal((await act('cse-head', id, 'approve')).status, 403);
  assert.equal((await act('cse-1', id, 'forward')).status, 403);
  assert.equal((await act('admin', id, 'approve')).status, 403);

  const forwarded = await act('cse-head', id, 'forward', { comment: 'Classes are covered' });
  assert.equal(forwarded.data.status, 'forwarded');
  assert.equal(forwarded.data.headComment, 'Classes are covered');
  assert.equal((await casualDays('cse-1', nextYear)).used, 0);
  assert.equal((await act('cse-head', id, 'reject')).status, 409);

  const approved = await act('registrar', id, 'approve');
  assert.equal(approved.data.status, 'approved');
  assert.equal(approved.data.registrarName, 'registrar');
  assert.equal((await casualDays('cse-1', nextYear)).used, 3);

  const { data: history } = await get('cse-1', '/balances/history');
  assert.equal(history.length, 1);
  assert.deepEqual(
    [history[0].previousBalance, history[0].deductedDays, history[0].newBalance],
    [10, 3, 7]
  );
});

test('each role sees only the requests it may see', async () => {
  const { data } = await apply('cse-2', `${nextYear}-04-01`, `${nextYear}-04-01`);
  const total = async (name) => (await get(name, '/leaves')).data.length;

  assert.equal(await total('cse-1'), 1);
  assert.equal(await total('cse-2'), 1);
  assert.equal(await total('cse-head'), 2);
  assert.equal(await total('law-head'), 0);
  assert.equal(await total('registrar'), 1);
  assert.equal(await total('admin'), 2);

  assert.equal((await get('cse-2', `/leaves/${data.id}`)).status, 200);
  assert.equal((await get('cse-1', `/leaves/${data.id}`)).status, 404);
  assert.equal((await get('law-head', `/leaves/${data.id}`)).status, 404);
  assert.equal((await get('registrar', `/leaves/${data.id}`)).status, 404);
});

test('overlapping dates and too many days are refused', async () => {
  const overlap = await apply('cse-1', `${nextYear}-03-03`, `${nextYear}-03-05`);
  assert.equal(overlap.status, 409);
  assert.match(overlap.error, /overlap/);

  await apply('cse-1', `${nextYear}-05-01`, `${nextYear}-05-05`);
  const tooMany = await apply('cse-1', `${nextYear}-06-01`, `${nextYear}-06-03`);
  assert.equal(tooMany.status, 409);
  assert.match(tooMany.error, /2 day\(s\) available after pending requests, 3 requested/);
});

test('the same request sent five times at once is saved once', async () => {
  const day = `${nextYear}-07-01`;
  const results = await Promise.all([1, 2, 3, 4, 5].map(() => apply('cse-3', day, day)));
  assert.deepEqual(results.map((r) => r.status).sort(), [201, 409, 409, 409, 409]);
});

test('applying, approving and reading the balance together never fails', async () => {
  const waiting = [];
  for (const day of ['10', '11', '12']) {
    const { data } = await apply('cse-2', `${nextYear}-12-${day}`, `${nextYear}-12-${day}`, { leaveTypeId: 'duty' });
    await act('cse-head', data.id, 'forward');
    waiting.push(data.id);
  }
  const results = await Promise.all([
    ...waiting.map((id) => act('registrar', id, 'approve')),
    ...['20', '21', '22'].map((day) =>
      apply('cse-2', `${nextYear}-12-${day}`, `${nextYear}-12-${day}`, { leaveTypeId: 'duty' })
    ),
    get('cse-2', '/balances'),
  ]);
  assert.deepEqual(results.map((r) => r.status), [200, 200, 200, 201, 201, 201, 200]);
});

test('five approvals at once deduct the days once', async () => {
  const { data } = await apply('cse-3', `${nextYear}-08-01`, `${nextYear}-08-04`);
  await act('cse-head', data.id, 'forward');
  const results = await Promise.all([1, 2, 3, 4, 5].map(() => act('registrar', data.id, 'approve')));
  assert.deepEqual(results.map((r) => r.status).sort(), [200, 409, 409, 409, 409]);
  assert.equal((await casualDays('cse-3', nextYear)).used, 4);
});

test('approval is refused, and nothing is saved, when the days are not enough', async () => {
  const { data } = await apply('cse-3', `${nextYear}-09-01`, `${nextYear}-09-02`);
  await act('cse-head', data.id, 'forward');
  const setTotal = (days) =>
    pool.query("UPDATE leave_balances SET total_days = ? WHERE leave_type_id = 'casual' AND used_days = 4", [days]);

  await setTotal(5);
  const result = await act('registrar', data.id, 'approve');
  assert.equal(result.status, 409);
  assert.equal(result.error, 'Insufficient leave balance: 1 day(s) left, 2 requested.');
  assert.equal((await get('registrar', `/leaves/${data.id}`)).data.status, 'forwarded');
  assert.equal((await casualDays('cse-3', nextYear)).used, 4);
  await setTotal(10);
});

test('head and registrar can reject, and no days are taken', async () => {
  const first = await apply('cse-2', `${nextYear}-10-01`, `${nextYear}-10-02`);
  const byHead = await act('cse-head', first.data.id, 'reject', { comment: 'Exam duty' });
  assert.equal(byHead.data.status, 'rejected');
  assert.equal(byHead.data.headComment, 'Exam duty');

  const second = await apply('cse-2', `${nextYear}-10-01`, `${nextYear}-10-02`);
  await act('cse-head', second.data.id, 'forward');
  assert.equal((await act('registrar', second.data.id, 'reject')).data.status, 'rejected');
  assert.equal((await act('registrar', second.data.id, 'approve')).status, 409);
  assert.equal((await casualDays('cse-2', nextYear)).used, 0);
});

test('cancelling an approved leave before it starts gives the days back once', async () => {
  const { data: leaves } = await get('cse-1', '/leaves');
  const { id } = leaves.find((leave) => leave.status === 'approved');

  assert.equal((await act('cse-2', id, 'cancel')).status, 404);
  const results = await Promise.all([1, 2, 3].map(() => act('cse-1', id, 'cancel', { reason: 'Plan changed' })));
  assert.deepEqual(results.map((r) => r.status).sort(), [200, 409, 409]);
  assert.equal((await casualDays('cse-1', nextYear)).used, 0);

  const { data: history } = await get('cse-1', '/balances/history');
  assert.deepEqual([history[0].action, history[0].restoredDays, history[0].newBalance], ['restore', 3, 10]);
  assert.equal((await get('registrar', `/leaves/${id}`)).data.status, 'cancelled');
});

test('an approved leave that has started cannot be cancelled', async () => {
  const day = new Date().toLocaleDateString('en-CA', { timeZone: 'Asia/Dhaka' });
  const { data } = await apply('cse-2', day, day, { isHalfDay: true });
  assert.strictEqual(data.isHalfDay, true);
  await act('cse-head', data.id, 'forward');
  await act('registrar', data.id, 'approve');

  const result = await act('cse-2', data.id, 'cancel');
  assert.equal(result.status, 409);
  assert.equal((await casualDays('cse-2', Number(day.slice(0, 4)))).used, 1);
});

test('balance shows total, used, pending and remaining', async () => {
  const start = `${year}-01-10`;
  await apply('cse-1', start, `${year}-01-11`);
  const { data } = await get('cse-1', '/balances');
  assert.equal(data.length, 6);
  const casual = data.find((item) => item.leaveTypeId === 'casual');
  assert.deepEqual([casual.total, casual.used, casual.pending, casual.remaining], [10, 0, 2, 10]);
  assert.equal((await get('cse-head', '/balances')).status, 403);
});

test('nothing is saved when a step of the approval fails', async () => {
  const { data } = await apply('cse-2', `${nextYear}-11-01`, `${nextYear}-11-02`);
  await act('cse-head', data.id, 'forward');
  await pool.query('RENAME TABLE audit_logs TO audit_logs_off');
  const result = await act('registrar', data.id, 'approve');
  await pool.query('RENAME TABLE audit_logs_off TO audit_logs');

  assert.equal(result.status, 500);
  assert.equal((await get('registrar', `/leaves/${data.id}`)).data.status, 'forwarded');
  assert.equal((await casualDays('cse-2', nextYear)).used, 0);
});

test('a document is saved with the leave and opened only by people who may see it', async () => {
  const file = Buffer.from('%PDF-1.4 test').toString('base64');
  const dates = [`${nextYear}-02-01`, `${nextYear}-02-01`];

  const fake = Buffer.from('<html>').toString('base64');
  assert.equal((await apply('cse-2', ...dates, { document: { fileName: 'a.pdf', file: fake } })).status, 400);

  const { status, data } = await apply('cse-2', ...dates, { document: { fileName: 'proof.pdf', file } });
  assert.equal(status, 201);
  assert.equal(data.documentName, 'proof.pdf');

  const path = `/leaves/${data.id}/document`;
  assert.equal((await get('cse-2', path)).text, '%PDF-1.4 test');
  assert.equal((await get('cse-head', path)).status, 200);
  assert.equal((await get('cse-1', path)).status, 404);
  assert.equal((await get('law-head', path)).status, 404);
  assert.equal((await call('GET', path)).status, 401);
  await act('cse-2', data.id, 'cancel');
});

test('report is for registrar and admin only', async () => {
  const { data } = await get('registrar', `/reports/leaves?year=${nextYear}`);
  const approved = data.find((row) => row.status === 'approved');
  assert.deepEqual(
    [approved.departmentName, approved.leaveTypeName, approved.requests, approved.days],
    ['Computer Science & Engineering', 'Casual Leave', 1, 4]
  );
  assert.equal((await get('admin', '/reports/leaves')).status, 200);
  assert.equal((await get('cse-head', '/reports/leaves')).status, 403);
  assert.equal((await get('cse-1', '/reports/leaves')).status, 403);
});

test('the reviewers see the changed profile of a faculty member', async () => {
  const { data: leave } = await apply('cse-3', `${nextYear}-11-02`, `${nextYear}-11-03`);
  await act('cse-head', leave.id, 'forward');

  // Until then everyone sees the number of the registration
  const { data: registered } = await get('cse-3', '/me');
  assert.match(registered.phone, /^01\d{9}$/);
  for (const name of ['cse-head', 'registrar', 'admin']) {
    assert.equal((await get(name, `/leaves/${leave.id}`)).data.applicantPhone, registered.phone);
  }

  const profile = { fullName: 'Changed Name', phone: '01799999999', office: 'Room 402' };
  assert.equal((await call('PUT', '/me', tokens['cse-3'], profile)).status, 200);
  const file = 'iVBORw0KGgo=';
  const { data: me } = await call('PUT', '/me/photo', tokens['cse-3'], { file });

  for (const name of ['cse-head', 'registrar', 'admin']) {
    const { data } = await get(name, `/leaves/${leave.id}`);
    assert.equal(data.applicantName, 'Changed Name');
    assert.equal(data.applicantPhone, '01799999999');
    assert.equal(data.applicantOffice, 'Room 402');
    assert.equal(data.applicantPhoto, me.photoUrl);
  }
  assert.equal((await get('law-head', `/leaves/${leave.id}`)).status, 404);
  await call('DELETE', '/me/photo', tokens['cse-3']);
});
