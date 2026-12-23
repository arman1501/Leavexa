const { test, before, after } = require('node:test');
const assert = require('node:assert');
const { pool, tokens, uids, call, firebase, newAccount, addStaff, addFaculty, start, stop } = require('./helpers/setup');

const change = (by, name, action, body) =>
  call('PATCH', `/users/${uids[name]}/${action}`, tokens[by], body);

before(async () => {
  await start();
  await addStaff('admin', 'admin', null);
  await addStaff('registrar', 'registrar', null);
  await addStaff('cse-head', 'department_head', 'dept_cse');
  await addFaculty('cse-1', 'dept_cse');
  await addFaculty('cse-2', 'dept_cse');
  await addFaculty('law-1', 'dept_law');
});
after(stop);

test('a user without login is refused', async () => {
  assert.equal((await call('GET', '/users')).status, 401);
});

test('a pending faculty cannot use a protected API', async () => {
  const result = await call('GET', '/users', tokens['cse-1']);
  assert.equal(result.status, 403);
  assert.equal(result.error, 'Your account is pending admin approval.');
});

test('only the admin can decide a registration', async () => {
  for (const role of ['registrar', 'cse-head', 'cse-1']) {
    for (const action of ['approve', 'reject', 'status', 'department', 'password', 'email']) {
      assert.equal((await change(role, 'cse-2', action, {})).status, 403);
    }
  }
});

test('two approvals at the same moment are saved once', async () => {
  const results = await Promise.all([1, 2, 3].map(() => change('admin', 'cse-1', 'approve')));
  assert.deepEqual(results.map((r) => r.status).sort(), [200, 409, 409]);

  const [logs] = await pool.query("SELECT * FROM audit_logs WHERE action = 'FACULTY_APPROVE'");
  assert.equal(logs.length, 1);
  assert.equal(logs[0].target_id, uids['cse-1']);
  await change('admin', 'law-1', 'approve');
});

test('an approved faculty passes the login check but has no admin rights', async () => {
  const result = await call('GET', '/users', tokens['cse-1']);
  assert.equal(result.status, 403);
  assert.equal(result.error, 'You do not have permission to do this.');
});

test('admin sees everyone, a head sees only their own faculty', async () => {
  assert.equal((await call('GET', '/users', tokens.admin)).data.length, 6);

  const own = await call('GET', '/users', tokens['cse-head']);
  assert.deepEqual(own.data.map((user) => user.employeeId), ['CSE-1']);
  assert.equal((await call('GET', '/users', tokens.registrar)).status, 403);
});

test('a rejected faculty is blocked and the reason is saved', async () => {
  const result = await change('admin', 'cse-2', 'reject', { reason: 'Wrong Employee ID' });
  assert.equal(result.data.approvalStatus, 'rejected');
  assert.equal(result.data.rejectionReason, 'Wrong Employee ID');

  const blocked = await call('GET', '/users', tokens['cse-2']);
  assert.equal(blocked.error, 'Your registration has been rejected.');
  assert.equal((await change('admin', 'cse-2', 'reject')).status, 409);
});

test('a disabled account is blocked at once and can be enabled again', async () => {
  assert.equal((await change('admin', 'cse-head', 'status', { isActive: false })).status, 200);
  const blocked = await call('GET', '/users', tokens['cse-head']);
  assert.equal(blocked.error, 'Your account has been deactivated.');

  await change('admin', 'cse-head', 'status', { isActive: true });
  assert.equal((await call('GET', '/users', tokens['cse-head'])).status, 200);
});

test('admin cannot disable their own account', async () => {
  assert.equal((await change('admin', 'admin', 'status', { isActive: false })).status, 409);
});

test('a transfer moves the faculty to the new head', async () => {
  assert.equal((await change('admin', 'law-1', 'department', { departmentId: 'none' })).status, 400);
  assert.equal((await change('admin', 'law-1', 'department', {})).status, 400);

  const moved = await change('admin', 'law-1', 'department', { departmentId: 'dept_cse' });
  assert.equal(moved.data.departmentName, 'Computer Science & Engineering');
  assert.equal((await call('GET', '/users', tokens['cse-head'])).data.length, 2);
  assert.equal((await change('admin', 'cse-head', 'department', { departmentId: 'dept_law' })).status, 409);
});

test('admin resets a password, and the old login stops at once', async () => {
  assert.equal((await change('admin', 'cse-head', 'password', { password: 'short' })).status, 400);
  assert.equal((await change('admin', 'admin', 'password', { password: 'newpass123' })).status, 409);
  assert.equal((await call('PATCH', '/users/none/password', tokens.admin, { password: 'newpass123' })).status, 404);

  await new Promise((resolve) => setTimeout(resolve, 1100));
  assert.equal((await change('admin', 'cse-head', 'password', { password: 'newpass123' })).status, 200);
  assert.equal((await call('GET', '/users', tokens['cse-head'])).status, 401);

  const email = 'cse-head@example.com';
  const oldLogin = await firebase('signInWithPassword', { email, password: 'secret123' });
  assert.equal(oldLogin.idToken, undefined);
  const newLogin = await firebase('signInWithPassword', { email, password: 'newpass123' });
  assert.equal((await call('GET', '/users', newLogin.idToken)).status, 200);

  const [logs] = await pool.query("SELECT * FROM audit_logs WHERE action = 'PASSWORD_RESET'");
  assert.equal(logs.length, 1);
  assert.doesNotMatch(JSON.stringify(logs), /newpass123/);
});

test('admin gives a staff account a new email', async () => {
  const email = 'real-head@example.com';
  assert.equal((await change('admin', 'cse-head', 'email', { email: 'wrong' })).status, 400);
  assert.equal((await change('admin', 'cse-1', 'email', { email })).status, 404);
  assert.equal((await change('admin', 'cse-head', 'email', { email: 'cse-1@example.com' })).status, 409);

  await newAccount('only-firebase@example.com');
  assert.equal((await change('admin', 'cse-head', 'email', { email: 'only-firebase@example.com' })).status, 409);
  const [[head]] = await pool.query('SELECT email FROM users WHERE firebase_uid = ?', [uids['cse-head']]);
  assert.equal(head.email, 'cse-head@example.com');

  assert.equal((await change('admin', 'cse-head', 'email', { email })).data.email, email);
  const login = await firebase('signInWithPassword', { email, password: 'newpass123' });
  assert.equal((await call('GET', '/me', login.idToken)).data.role, 'department_head');
});

test('admin creates a staff account that can log in', async () => {
  const staff = {
    email: 'New.Head@example.com',
    password: 'headpass123',
    fullName: 'New Head',
    employeeId: 'head-bng',
    role: 'department_head',
    departmentId: 'dept_bangla',
  };
  const add = (by, more) => call('POST', '/users/staff', tokens[by], { ...staff, ...more });

  assert.equal((await add('registrar')).status, 403);
  assert.equal((await add('admin', { role: 'admin' })).status, 400);
  assert.equal((await add('admin', { departmentId: null })).status, 400);
  assert.equal((await add('admin', { departmentId: 'none' })).status, 400);
  assert.equal((await add('admin', { employeeId: 'cse-1' })).status, 409);
  assert.equal((await add('admin')).status, 201);
  assert.equal((await add('admin')).status, 409);

  const login = await firebase('signInWithPassword', { email: 'new.head@example.com', password: 'headpass123' });
  assert.equal((await call('GET', '/me', login.idToken)).data.departmentId, 'dept_bangla');
});

test('nothing is saved when the audit log fails', async () => {
  await pool.query('RENAME TABLE audit_logs TO audit_logs_off');
  const result = await change('admin', 'cse-1', 'status', { isActive: false });
  await pool.query('RENAME TABLE audit_logs_off TO audit_logs');

  assert.equal(result.status, 500);
  const [rows] = await pool.query('SELECT is_active FROM users WHERE firebase_uid = ?', [uids['cse-1']]);
  assert.equal(rows[0].is_active, 1);
});
