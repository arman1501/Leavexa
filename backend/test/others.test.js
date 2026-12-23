const { test, before, after } = require('node:test');
const assert = require('node:assert');
const { pool, tokens, uids, call, addStaff, addFaculty, start, stop } = require('./helpers/setup');

before(async () => {
  await start();
  await pool.query("DELETE FROM departments WHERE id = 'dept_phy'");
  await addStaff('admin', 'admin', null);
  await addStaff('registrar', 'registrar', null);
  await addStaff('cse-head', 'department_head', 'dept_cse');
  await addFaculty('cse-1', 'dept_cse');
  await call('PATCH', `/users/${uids['cse-1']}/approve`, tokens.admin);
});
after(async () => {
  await pool.query("DELETE FROM departments WHERE id = 'dept_phy'");
  await pool.query("UPDATE leave_types SET default_days = 10 WHERE id = 'casual'");
  await stop();
});

test('a user edits only their own contact details', async () => {
  const result = await call('PUT', '/me', tokens['cse-1'], {
    fullName: 'New Name',
    phone: '01800000000',
    office: 'Room 5',
    role: 'admin',
    departmentId: 'dept_law',
  });
  assert.equal(result.data.fullName, 'New Name');
  assert.equal(result.data.office, 'Room 5');
  assert.equal(result.data.role, 'faculty');
  assert.equal(result.data.departmentId, 'dept_cse');
  assert.equal((await call('PUT', '/me', tokens['cse-1'], { fullName: '' })).status, 400);
});

test('staff write their own designation, faculty cannot', async () => {
  const form = { fullName: 'Dr. Rahim Uddin', phone: '01712345678', designation: 'Professor' };
  for (const name of ['cse-head', 'registrar', 'admin']) {
    const { data } = await call('PUT', '/me', tokens[name], form);
    assert.equal(data.fullName, 'Dr. Rahim Uddin');
    assert.equal(data.designation, 'Professor');
  }
  // Without the field the old one stays
  const { designation, ...rest } = form;
  assert.equal((await call('PUT', '/me', tokens.admin, rest)).data.designation, designation);
  assert.equal((await call('PUT', '/me', tokens.admin, { ...form, designation: '' })).status, 400);

  // The phone can stay empty until the person adds it
  assert.equal((await call('PUT', '/me', tokens.admin, { ...form, phone: '' })).data.phone, null);
  assert.equal((await call('PUT', '/me', tokens.admin, { ...form, phone: '123' })).data, undefined);

  const faculty = await call('PUT', '/me', tokens['cse-1'], { ...form, fullName: 'New Name' });
  assert.notEqual(faculty.data.designation, 'Professor');
});

test('a user changes and removes the profile photo', async () => {
  const file = Buffer.from('89504e470d0a1a0a', 'hex').toString('base64');
  const pdf = Buffer.from('%PDF').toString('base64');
  assert.equal((await call('PUT', '/me/photo', tokens['cse-1'], { file: pdf })).status, 400);

  const { data } = await call('PUT', '/me/photo', tokens['cse-1'], { file });
  assert.match(data.photoUrl, /^\/uploads\/photos\/.+\.png$/);
  assert.equal((await call('GET', `/..${data.photoUrl}`)).status, 200);

  assert.equal((await call('DELETE', '/me/photo', tokens['cse-1'])).data.photoUrl, null);
  assert.equal((await call('GET', `/..${data.photoUrl}`)).status, 404);
  const large = await call('PUT', '/me/photo', tokens['cse-1'], { file: 'a'.repeat(16 * 1024 * 1024) });
  assert.equal(large.status, 413);
});

test('only the admin changes departments, leave types and settings', async () => {
  for (const name of ['registrar', 'cse-head', 'cse-1']) {
    assert.equal((await call('POST', '/departments', tokens[name], {})).status, 403);
    assert.equal((await call('PUT', '/departments/dept_cse', tokens[name], {})).status, 403);
    assert.equal((await call('PUT', '/leave-types/casual', tokens[name], {})).status, 403);
    assert.equal((await call('PUT', '/settings/university', tokens[name], {})).status, 403);
    assert.equal((await call('GET', '/audit-logs', tokens[name])).status, 403);
  }
  assert.equal((await call('GET', '/leave-types')).status, 401);
});

test('admin adds and edits a department', async () => {
  const added = await call('POST', '/departments', tokens.admin, { name: 'Physics', shortCode: 'phy' });
  assert.equal(added.status, 201);
  assert.equal(added.data.id, 'dept_phy');
  assert.equal((await call('POST', '/departments', tokens.admin, { name: 'Physics', shortCode: 'phy' })).status, 409);

  const body = { name: 'Department of Physics', shortCode: 'PHY' };
  assert.equal((await call('PUT', '/departments/dept_phy', tokens.admin, body)).status, 200);
  assert.equal((await call('PUT', '/departments/none', tokens.admin, { name: 'None', shortCode: 'NONE' })).status, 404);
  assert.equal((await call('GET', '/departments')).data.length, 12);
});

test('new yearly days change the balances of this year', async () => {
  const casual = async () =>
    (await call('GET', '/balances', tokens['cse-1'])).data.find((item) => item.leaveTypeId === 'casual').total;

  assert.equal((await call('PUT', '/leave-types/casual', tokens.admin, { defaultDays: -1 })).status, 400);
  await call('PUT', '/leave-types/casual', tokens.admin, { defaultDays: 12 });
  assert.equal(await casual(), 12);
  await call('PUT', '/leave-types/casual', tokens.admin, { defaultDays: 15 });
  assert.equal(await casual(), 15);
  assert.equal((await call('GET', '/leave-types', tokens['cse-1'])).data.length, 6);
});

test('settings are read by everyone and changed by the admin', async () => {
  const { data } = await call('GET', '/settings', tokens['cse-1']);
  assert.equal(data.university.shortName, 'LU');

  const value = { ...data.university, phone: '01313084499' };
  const change = { value: { phone: value.phone } };
  assert.equal((await call('PUT', '/settings/university', tokens.admin, change)).status, 200);
  assert.equal((await call('PUT', '/settings/none', tokens.admin, { value })).status, 404);
  assert.deepEqual((await call('GET', '/settings', tokens['cse-1'])).data.university, value);
});

test('a user reads only their own notifications', async () => {
  const [[user]] = await pool.query('SELECT id FROM users WHERE firebase_uid = ?', [uids['cse-1']]);
  const [{ insertId }] = await pool.query(
    "INSERT INTO notifications (user_id, event_key, type, title, body) VALUES (?, 'test-1', 'general', 'Hello', 'Test')",
    [user.id]
  );
  const others = (await call('GET', '/notifications', tokens.admin)).data;
  assert.ok(others.every((item) => item.id !== insertId));
  assert.equal((await call('PATCH', `/notifications/${insertId}/read`, tokens.admin)).status, 404);

  const read = () => call('PATCH', `/notifications/${insertId}/read`, tokens['cse-1']);
  assert.equal((await read()).status, 200);
  assert.equal((await read()).status, 200);
  assert.strictEqual((await call('GET', '/notifications', tokens['cse-1'])).data[0].isRead, true);
});

test('a phone belongs to the last user who logged in on it', async () => {
  const device = { token: 'phone-1' };
  assert.equal((await call('POST', '/notifications/device', tokens['cse-1'], device)).status, 201);
  assert.equal((await call('POST', '/notifications/device', tokens.admin, device)).status, 201);
  await call('DELETE', '/notifications/device', tokens['cse-1'], device);

  const [rows] = await pool.query('SELECT user_id FROM device_tokens');
  const [[admin]] = await pool.query("SELECT id FROM users WHERE role = 'admin'");
  assert.deepEqual(rows.map((row) => row.user_id), [admin.id]);
  assert.equal((await call('POST', '/notifications/device', tokens.admin, {})).status, 400);
});

test('the audit log shows who changed what', async () => {
  const { data } = await call('GET', '/audit-logs', tokens.admin);
  const actions = data.map((log) => log.action);
  for (const action of ['FACULTY_APPROVE', 'DEPARTMENT_ADDED', 'LEAVE_TYPE_UPDATED', 'SETTING_UPDATED']) {
    assert.ok(actions.includes(action));
  }
  assert.equal(data[0].userRole, 'admin');
  assert.equal(data.find((log) => log.action === 'FACULTY_APPROVE').targetName, 'New Name');
});
