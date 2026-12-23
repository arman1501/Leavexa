process.env.DB_NAME = 'leavexa_test';
process.env.GCLOUD_PROJECT = 'demo-leavexa';
process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';

const app = require('../../src/app');
const pool = require('../../src/config/database');
const auth = require('../../src/config/firebase');
const messaging = require('../../src/config/messaging');

const emulator = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts';
// Keeps the push messages here instead of sending them to Firebase
const pushes = [];
messaging.sendEachForMulticast = async (message) => {
  pushes.push(message);
  const error = { code: 'messaging/installation-id-not-registered' };
  return { responses: message.fids.map((fid) => (fid.startsWith('removed') ? { error } : { success: true })) };
};

let server;
let api;

async function call(method, path, token, body) {
  const response = await fetch(api + path, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token && { Authorization: `Bearer ${token}` }),
    },
    body: body && JSON.stringify(body),
  });
  const isJson = response.headers.get('content-type').includes('json');
  return { status: response.status, ...(isJson ? await response.json() : { text: await response.text() }) };
}

async function firebase(action, body) {
  const response = await fetch(`${emulator}:${action}?key=test`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ returnSecureToken: true, ...body }),
  });
  return response.json();
}

async function newAccount(email, emailVerified = true) {
  const { localId } = await firebase('signUp', { email, password: 'secret123' });
  await auth.updateUser(localId, { emailVerified });
  return firebase('signInWithPassword', { email, password: 'secret123' });
}

const googleAccount = (email) =>
  firebase('signInWithIdp', {
    requestUri: 'http://localhost',
    postBody: `providerId=google.com&id_token=${encodeURIComponent(
      JSON.stringify({ sub: email, email, email_verified: true })
    )}`,
  });

const form = {
  fullName: 'Test Faculty',
  employeeId: 'lu-101',
  phone: '01700000000',
  departmentId: 'dept_thm',
  designation: 'Lecturer',
};

const tokens = {};
const uids = {};

async function addStaff(name, role, departmentId) {
  const { idToken, localId } = await newAccount(`${name}@example.com`);
  await pool.query(
    `INSERT INTO users (firebase_uid, full_name, email, employee_id, role, department_id, approval_status)
     VALUES (?, ?, ?, ?, ?, ?, 'approved')`,
    [localId, name, `${name}@example.com`, name, role, departmentId]
  );
  tokens[name] = idToken;
  uids[name] = localId;
}

async function addFaculty(name, departmentId) {
  const { idToken, localId } = await newAccount(`${name}@example.com`);
  await call('POST', '/register', idToken, { ...form, employeeId: name, departmentId });
  tokens[name] = idToken;
  uids[name] = localId;
}

async function start() {
  await fetch('http://127.0.0.1:9099/emulator/v1/projects/demo-leavexa/accounts', {
    method: 'DELETE',
  });
  const tables = [
    'audit_logs',
    'notifications',
    'device_tokens',
    'documents',
    'balance_history',
    'leave_approvals',
    'leave_requests',
    'leave_balances',
  ];
  for (const table of tables) await pool.query('DELETE FROM ??', [table]);
  await pool.query('UPDATE users SET reviewed_by = NULL');
  await pool.query('DELETE FROM users');
  server = app.listen(0);
  api = `http://127.0.0.1:${server.address().port}/api`;
  return api;
}

async function stop() {
  server?.close();
  await pool.end();
}

module.exports = {
  pool,
  pushes,
  form,
  tokens,
  uids,
  call,
  firebase,
  newAccount,
  googleAccount,
  addStaff,
  addFaculty,
  start,
  stop,
};
