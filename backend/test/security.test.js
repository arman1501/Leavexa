const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const { pool, tokens, uids, form, start, stop, call, newAccount, addStaff, addFaculty } = require('./helpers/setup');

const day = (add) => new Date(Date.now() + add * 86400000).toISOString().slice(0, 10);
let api;

before(async () => {
  api = await start();
  await addStaff('admin', 'admin', null);
  await addStaff('head', 'department_head', 'dept_cse');
  await addFaculty('one', 'dept_cse');
  await addFaculty('two', 'dept_cse');
  for (const name of ['one', 'two']) await call('PATCH', `/users/${uids[name]}/approve`, tokens.admin);
});
after(stop);

test('SQL written into a form is saved as plain text', async () => {
  const evil = "x'); DROP TABLE users; --";
  const { data } = await call('POST', '/leaves', tokens.one, {
    leaveTypeId: 'casual', startDate: day(3), endDate: day(3), reason: evil,
  });
  assert.equal(data.reason, evil);

  for (const id of ["1' OR '1'='1", '1 OR 1=1', '-1', '99999999999999999999', '1.5', 'abc']) {
    const { status } = await call('GET', `/leaves/${encodeURIComponent(id)}`, tokens.two);
    assert.ok([400, 404].includes(status), `${id}: ${status}`);
  }
  const uid = encodeURIComponent("' OR 1=1 -- ");
  assert.equal((await call('PATCH', `/users/${uid}/approve`, tokens.admin)).status, 409);
  assert.ok((await pool.query('SELECT COUNT(*) AS n FROM users'))[0][0].n === 4);
});

test('a false or changed token is refused', async () => {
  const [head, body] = tokens.one.split('.');
  const other = Buffer.from(JSON.stringify({ sub: uids.admin, user_id: uids.admin })).toString('base64url');
  for (const token of ['abc', `${head}.${other}.`, `${head}.${body.slice(0, 40)}.`, `${tokens.one} x`.slice(5)]) {
    assert.equal((await call('GET', '/me', token)).status, 401);
  }
});

test('broken requests get a clear 4xx answer and show no code', async () => {
  const send = (path, options) => fetch(api + path, options);
  const headers = { 'Content-Type': 'application/json', Authorization: `Bearer ${tokens.one}` };

  const answers = [
    await send('/leaves', { method: 'POST', headers, body: '{"leaveTypeId":' }),
    await send('/leaves', { method: 'POST', headers: { Authorization: headers.Authorization } }),
    await send('/leaves', { method: 'POST', headers, body: '[]' }),
    await send('/leaves', { method: 'POST', headers, body: '"text"' }),
    await send('/leaves/%E0%A4%A', { headers }),
    await send('/leaves', { method: 'POST', headers: { ...headers, 'Content-Encoding': 'abc' }, body: '{}' }),
    await send('/leaves', { method: 'POST', headers: { ...headers, 'Content-Type': 'application/json; charset=abc' }, body: '{}' }),
  ];
  for (const [i, answer] of answers.entries()) {
    assert.ok(answer.status >= 400 && answer.status < 500, `request ${i}: ${answer.status}`);
    const { error } = await answer.json();
    assert.doesNotMatch(error, /node_modules|SELECT|at /, error);
  }
});

test('a file outside the photos folder cannot be read', async () => {
  const root = api.replace('/api', '');
  for (const path of ['/uploads/documents/', '/uploads/photos/..%2f..%2f.env', '/uploads/photos/%2e%2e/%2e%2e/package.json', '/.env']) {
    assert.equal((await fetch(root + path)).status, 404, path);
  }
});

test('answers hide the server name and carry the safety headers', async () => {
  const { headers } = await fetch(`${api}/departments`);
  assert.equal(headers.get('x-powered-by'), null);
  assert.equal(headers.get('x-content-type-options'), 'nosniff');
  assert.ok(Number(headers.get('x-ratelimit-limit') || headers.get('ratelimit-limit')) > 0);
});

test('one faculty cannot read or change the leave of another', async () => {
  const [leave] = (await call('GET', '/leaves', tokens.one)).data;
  assert.equal((await call('GET', `/leaves/${leave.id}`, tokens.two)).status, 404);
  assert.equal((await call('PATCH', `/leaves/${leave.id}/cancel`, tokens.two, { reason: 'x' })).status, 404);
  assert.equal((await call('GET', '/leaves', tokens.two)).data.length, 0);
});

test('ten registrations with one Employee ID at once save one user', async () => {
  const accounts = await Promise.all(
    Array.from({ length: 10 }, (_, i) => newAccount(`race${i}@example.com`))
  );
  const answers = await Promise.all(
    accounts.map(({ idToken }) => call('POST', '/register', idToken, { ...form, employeeId: 'RACE-1' }))
  );
  assert.deepEqual(answers.map((a) => a.status).sort(), [201, ...Array(9).fill(409)]);
});

test('MySQL itself refuses wrong rows', async () => {
  const [[user]] = await pool.query('SELECT id FROM users WHERE employee_id = ?', ['ONE']);
  const refused = (sql, values, code) => assert.rejects(pool.query(sql, values), { code });

  await refused('DELETE FROM users WHERE id = ?', [user.id], 'ER_ROW_IS_REFERENCED_2');
  await refused("DELETE FROM departments WHERE id = 'dept_cse'", [], 'ER_ROW_IS_REFERENCED_2');
  await refused("DELETE FROM leave_types WHERE id = 'casual'", [], 'ER_ROW_IS_REFERENCED_2');
  await refused(
    "INSERT INTO leave_balances (user_id, leave_type_id, year, total_days, used_days) VALUES (?, 'casual', 2099, 5, 6)",
    [user.id], 'ER_CHECK_CONSTRAINT_VIOLATED'
  );
  await refused(
    "INSERT INTO leave_balances (user_id, leave_type_id, year, total_days, used_days) VALUES (999999, 'casual', 2099, 5, 0)",
    [], 'ER_NO_REFERENCED_ROW_2'
  );
});
