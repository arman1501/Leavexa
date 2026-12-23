const { test, before, after } = require('node:test');
const assert = require('node:assert');
const { pool, form, call, firebase, newAccount, googleAccount, start, stop } = require('./helpers/setup');

before(start);
after(stop);

test('department list is open and has 11 departments', async () => {
  const result = await call('GET', '/departments');
  assert.equal(result.status, 200);
  assert.equal(result.data.length, 11);
});

test('profile needs a real token', async () => {
  assert.equal((await call('GET', '/me')).status, 401);
  assert.equal((await call('GET', '/me', 'fake-token')).status, 401);
});

test('new email user registers as a pending faculty', async () => {
  const { idToken } = await newAccount('faculty1@example.com');
  assert.equal((await call('GET', '/me', idToken)).status, 404);

  const result = await call('POST', '/register', idToken, form);
  assert.equal(result.status, 201);
  assert.equal(result.data.role, 'faculty');
  assert.equal(result.data.approvalStatus, 'pending');
  assert.equal(result.data.employeeId, 'LU-101');
  assert.equal(result.data.departmentName, 'Tourism & Hospitality Management');

  const profile = await call('GET', '/me', idToken);
  assert.equal(profile.data.email, 'faculty1@example.com');
  assert.strictEqual(profile.data.isActive, true);
});

test('an email that was not verified cannot register', async () => {
  const { idToken } = await newAccount('notreal@example.com', false);
  assert.equal((await call('POST', '/register', idToken, { ...form, employeeId: 'LU-150' })).status, 403);

  const [rows] = await pool.query("SELECT id FROM users WHERE email = 'notreal@example.com'");
  assert.equal(rows.length, 0);
});

test('role and status sent by the app are ignored', async () => {
  const { idToken } = await newAccount('faculty2@example.com');
  const result = await call('POST', '/register', idToken, {
    ...form,
    employeeId: 'LU-102',
    role: 'admin',
    approvalStatus: 'approved',
    email: 'other@example.com',
  });
  assert.equal(result.data.role, 'faculty');
  assert.equal(result.data.approvalStatus, 'pending');
  assert.equal(result.data.email, 'faculty2@example.com');
});

test('registering twice makes only one row', async () => {
  const { idToken } = await newAccount('faculty3@example.com');
  const data = { ...form, employeeId: 'LU-103' };
  const results = await Promise.all([1, 2, 3].map(() => call('POST', '/register', idToken, data)));
  assert.deepEqual(results.map((r) => r.status).sort(), [201, 409, 409]);

  const [rows] = await pool.query("SELECT id FROM users WHERE email = 'faculty3@example.com'");
  assert.equal(rows.length, 1);
});

test('used Employee ID is refused', async () => {
  const { idToken } = await newAccount('faculty4@example.com');
  const result = await call('POST', '/register', idToken, form);
  assert.equal(result.status, 409);
  assert.equal(result.error, 'This Employee ID is already registered.');
});

test('wrong form values are refused', async () => {
  const { idToken } = await newAccount('faculty5@example.com');
  const wrong = [
    { fullName: '' },
    { employeeId: 'a b' },
    { phone: undefined },
    { phone: '017000000001' },
    { phone: '0170000000' },
    { phone: '01200000000' },
    { departmentId: 'dept_none' },
    { designation: 'Dean' },
  ];
  for (const change of wrong) {
    const result = await call('POST', '/register', idToken, { ...form, employeeId: 'LU-105', ...change });
    assert.equal(result.status, 400);
  }
  assert.equal((await call('POST', '/register', idToken)).status, 400);
});

test('Google user registers and logs in again without a second row', async () => {
  const first = await googleAccount('google1@example.com');
  assert.equal((await call('GET', '/me', first.idToken)).status, 404);
  const data = { ...form, employeeId: 'LU-106' };
  assert.equal((await call('POST', '/register', first.idToken, data)).status, 201);

  const again = await googleAccount('google1@example.com');
  assert.equal((await call('GET', '/me', again.idToken)).data.approvalStatus, 'pending');
});

test('staff can use the password login but not Google', async () => {
  const staff = await newAccount('head@example.com', false);
  await pool.query(
    `INSERT INTO users (firebase_uid, full_name, email, employee_id, role, department_id, approval_status)
     VALUES (?, 'Test Head', 'head@example.com', 'HEAD-1', 'department_head', 'dept_cse', 'approved')`,
    [staff.localId]
  );
  assert.equal((await call('GET', '/me', staff.idToken)).data.role, 'department_head');

  const google = await googleAccount('head@example.com');
  assert.equal(google.localId, staff.localId);
  assert.equal((await call('GET', '/me', google.idToken)).status, 403);
});

test('unknown address gives 404', async () => {
  assert.equal((await call('GET', '/nothing')).status, 404);
});
