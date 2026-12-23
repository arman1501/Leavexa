const { test, before, after } = require('node:test');
const assert = require('node:assert');
const { pool, tokens, uids, call, newAccount, addStaff, addFaculty, start, stop } = require('./helpers/setup');

const everyone = ['faculty', 'head', 'registrar', 'admin'];

// Every protected API and the roles that may use it
const permissions = [
  ['GET', '/me', everyone],
  ['PUT', '/me', everyone],
  ['PUT', '/me/photo', everyone],
  ['DELETE', '/me/photo', everyone],
  ['GET', '/leave-types', everyone],
  ['GET', '/settings', everyone],
  ['GET', '/notifications', everyone],
  ['PATCH', '/notifications/0/read', everyone],
  ['POST', '/notifications/device', everyone],
  ['DELETE', '/notifications/device', everyone],
  ['GET', '/leaves', everyone],
  ['GET', '/leaves/0', everyone],
  ['GET', '/leaves/0/document', everyone],
  ['GET', '/balances', ['faculty']],
  ['GET', '/balances/history', ['faculty']],
  ['POST', '/leaves', ['faculty']],
  ['PATCH', '/leaves/0/cancel', ['faculty']],
  ['PATCH', '/leaves/0/joining', ['faculty']],
  ['PATCH', '/leaves/0/joining/confirm', ['head']],
  ['PATCH', '/leaves/0/forward', ['head']],
  ['PATCH', '/leaves/0/approve', ['registrar']],
  ['PATCH', '/leaves/0/reject', ['head', 'registrar']],
  ['GET', '/users', ['head', 'admin']],
  ['POST', '/users/staff', ['admin']],
  ['PATCH', '/users/none/approve', ['admin']],
  ['PATCH', '/users/none/reject', ['admin']],
  ['PATCH', '/users/none/status', ['admin']],
  ['PATCH', '/users/none/department', ['admin']],
  ['PATCH', '/users/none/password', ['admin']],
  ['PATCH', '/users/none/email', ['admin']],
  ['POST', '/departments', ['admin']],
  ['PUT', '/departments/none', ['admin']],
  ['PUT', '/leave-types/none', ['admin']],
  ['PUT', '/settings/none', ['admin']],
  ['GET', '/reports/leaves', ['registrar', 'admin']],
  ['GET', '/audit-logs', ['admin']],
];

const send = (method, path, token) => call(method, path, token, method === 'GET' ? undefined : {});

before(async () => {
  await start();
  await addStaff('admin', 'admin', null);
  await addStaff('registrar', 'registrar', null);
  await addStaff('head', 'department_head', 'dept_cse');
  await addFaculty('faculty', 'dept_cse');
  await call('PATCH', `/users/${uids.faculty}/approve`, tokens.admin);
  await addFaculty('pending', 'dept_cse');
});
after(stop);

for (const role of everyone) {
  test(`${role} can use only the APIs of this role`, async () => {
    for (const [method, path, roles] of permissions) {
      const { status } = await send(method, path, tokens[role]);
      assert.equal(status !== 403, roles.includes(role), `${method} ${path} gave ${status}`);
      assert.ok(status < 500, `${method} ${path} gave ${status}`);
    }
  });
}

test('nothing works without login or before the approval', async () => {
  for (const [method, path] of permissions) {
    assert.equal((await send(method, path)).status, 401, `${method} ${path}`);
    // A pending user may only read the own profile and save the phone, to hear about the approval
    const isAllowed = (method === 'GET' && path === '/me') || path === '/notifications/device';
    const { status } = await send(method, path, tokens.pending);
    assert.equal(status !== 403, isAllowed, `${method} ${path} gave ${status}`);
  }
});

test('a deactivated user of any role is stopped at once', async () => {
  for (const role of ['faculty', 'head', 'registrar']) {
    await call('PATCH', `/users/${uids[role]}/status`, tokens.admin, { isActive: false });
    assert.equal((await call('GET', '/leaves', tokens[role])).status, 403);
    await call('PATCH', `/users/${uids[role]}/status`, tokens.admin, { isActive: true });
    assert.equal((await call('GET', '/leaves', tokens[role])).status, 200);
  }
});

test('nobody can choose the own role', async () => {
  const { idToken } = await newAccount('clever@example.com');
  const form = {
    fullName: 'Clever User',
    employeeId: 'lu-900',
    phone: '01700000001',
    departmentId: 'dept_cse',
    designation: 'Lecturer',
    role: 'admin',
    approvalStatus: 'approved',
  };
  await call('POST', '/register', idToken, form);
  const { data } = await call('GET', '/me', idToken);
  assert.equal(data.role, 'faculty');
  assert.equal(data.approvalStatus, 'pending');

  await call('PUT', '/me', tokens.faculty, { ...form, role: 'admin' });
  const [[user]] = await pool.query('SELECT role FROM users WHERE firebase_uid = ?', [uids.faculty]);
  assert.equal(user.role, 'faculty');
});
