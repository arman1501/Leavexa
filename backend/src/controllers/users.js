const { z } = require('zod');
const pool = require('../config/database');
const firebaseAuth = require('../config/firebase');
const transaction = require('../config/transaction');
const { ApiError } = require('../middleware/errors');
const { addAuditLog } = require('../models/audit');
const { fullName, employeeId, mobile } = require('../models/rules');
const { notify } = require('../models/notification');
const { findUserByUid, listUsers, listFacultyOfDepartment } = require('../models/user');

const rejectSchema = z.object({
  reason: z.string().trim().max(255, 'The reason is too long.').optional(),
});
const commentSchema = z.object({ comment: z.string().trim().max(500, 'The comment is too long.').optional() });
const statusSchema = z.object({ isActive: z.boolean('Please choose active or inactive.') });
const departmentSchema = z.object({
  departmentId: z.string('Please select a valid department.').min(1, 'Please select a valid department.'),
});

const passwordSchema = z.object({
  password: z
    .string('Please enter the new password.')
    .min(8, 'The password must have at least 8 characters.')
    .max(100, 'The password is too long.'),
});

const emailSchema = z.object({
  email: z.email('Please enter a valid email address.').toLowerCase().max(190, 'The email is too long.'),
});

const staffSchema = z.object({
  fullName,
  employeeId,
  role: z.enum(['department_head', 'registrar'], 'Please select a valid role.'),
  departmentId: z.string().nullish(),
  designation: z.string().trim().max(80, 'The designation is too long.').nullish(),
  phone: mobile.nullish(),
});

async function getUsers(req, res) {
  const { role, departmentId } = req.user;
  const users = role === 'admin' ? await listUsers() : await listFacultyOfDepartment(departmentId);
  res.json({ data: users });
}

// Runs one UPDATE and writes the audit log in the same transaction, then tells the user
async function updateUser(req, res, { sql, values, action, details, news, refused }) {
  const { uid } = req.params;

  const saved = await transaction(async (connection) => {
    const [result] = await connection.query(sql, [...values, uid]);
    if (result.affectedRows === 0) return false;

    await addAuditLog(connection, {
      userId: req.user.id,
      action,
      targetType: 'user',
      targetId: uid,
      details,
    });
    return true;
  });

  if (!saved) return res.status(409).json({ error: refused });

  const user = await findUserByUid(uid);
  if (news) await notify([user.id], { key: `${action}-${user.id}-${Date.now()}`, ...news });
  res.json({ data: user });
}

function approveFaculty(req, res) {
  const { comment } = commentSchema.parse(req.body || {});

  return updateUser(req, res, {
    sql: `UPDATE users
          SET approval_status = 'approved', is_active = TRUE, rejection_reason = NULL,
              reviewed_by = ?, reviewed_at = NOW()
          WHERE role = 'faculty' AND approval_status <> 'approved' AND firebase_uid = ?`,
    values: [req.user.id],
    action: 'FACULTY_APPROVE',
    details: { comment },
    news: {
      type: 'account_approved',
      title: 'Account Approved!',
      body: `Your Leavexa faculty account has been approved by the Administrator.${comment ? ` Comment: ${comment}` : ''}`,
    },
    refused: 'This registration cannot be approved.',
  });
}

function rejectFaculty(req, res) {
  const { reason = 'Verification criteria not satisfied.' } = rejectSchema.parse(req.body || {});

  return updateUser(req, res, {
    sql: `UPDATE users
          SET approval_status = 'rejected', is_active = FALSE, rejection_reason = ?,
              reviewed_by = ?, reviewed_at = NOW()
          WHERE role = 'faculty' AND approval_status = 'pending' AND firebase_uid = ?`,
    values: [reason, req.user.id],
    action: 'FACULTY_REJECT',
    details: { reason },
    news: {
      type: 'account_rejected',
      title: 'Account Registration Rejected',
      body: `Your faculty registration was not approved. Reason: ${reason}`,
    },
    refused: 'This registration is not pending.',
  });
}

function changeStatus(req, res) {
  const { isActive } = statusSchema.parse(req.body);

  if (req.params.uid === req.user.uid) {
    return res.status(409).json({ error: 'You cannot change the status of your own account.' });
  }

  return updateUser(req, res, {
    sql: `UPDATE users SET is_active = ?
          WHERE approval_status = 'approved' AND firebase_uid = ?`,
    values: [isActive],
    action: isActive ? 'USER_ACTIVATED' : 'USER_DEACTIVATED',
    refused: 'Only an approved account can be changed.',
  });
}

async function changeDepartment(req, res) {
  const { departmentId } = departmentSchema.parse(req.body);

  const [departments] = await pool.query(
    'SELECT name FROM departments WHERE id = ? AND is_active = TRUE',
    [departmentId]
  );
  if (departments.length === 0) {
    return res.status(400).json({ error: 'Please select a valid department.' });
  }

  return updateUser(req, res, {
    sql: `UPDATE users SET department_id = ?
          WHERE role = 'faculty' AND department_id <> ? AND firebase_uid = ?`,
    values: [departmentId, departmentId],
    action: 'FACULTY_DEPARTMENT_TRANSFER',
    details: { departmentId },
    news: {
      type: 'department_changed',
      title: 'Department Assignment Updated',
      body: `Your official department has been updated to ${departments[0].name}.`,
    },
    refused: 'This faculty member cannot be moved to that department.',
  });
}

// The password goes to Firebase only. MySQL keeps who reset it and when
async function resetPassword(req, res) {
  const { password } = passwordSchema.parse(req.body);
  const { uid } = req.params;

  if (uid === req.user.uid) {
    return res.status(409).json({ error: 'Please change your own password from Settings.' });
  }
  if (!(await findUserByUid(uid))) {
    return res.status(404).json({ error: 'User not found.' });
  }

  await firebaseAuth.updateUser(uid, { password });
  await firebaseAuth.revokeRefreshTokens(uid);
  await addAuditLog(pool, {
    userId: req.user.id,
    action: 'PASSWORD_RESET',
    targetType: 'user',
    targetId: uid,
  });
  res.json({ data: { reset: true } });
}

// For a new Department Head, Registrar or Admin email. Faculty keep the email they registered with
async function changeStaffEmail(req, res) {
  const { email } = emailSchema.parse(req.body);
  const { uid } = req.params;

  try {
    await transaction(async (connection) => {
      const [result] = await connection.query(
        "UPDATE users SET email = ? WHERE role <> 'faculty' AND firebase_uid = ?",
        [email, uid]
      );
      if (result.affectedRows === 0) throw new ApiError(404, 'Staff account not found.');

      await addAuditLog(connection, {
        userId: req.user.id,
        action: 'STAFF_EMAIL_CHANGED',
        targetType: 'user',
        targetId: uid,
        details: { email },
      });
      // If Firebase refuses the email, MySQL goes back too
      await firebaseAuth.updateUser(uid, { email, emailVerified: false });
    });
  } catch (error) {
    if (error.code !== 'ER_DUP_ENTRY' && error.code !== 'auth/email-already-exists') throw error;
    throw new ApiError(409, 'This email is already used.');
  }

  await firebaseAuth.revokeRefreshTokens(uid);
  res.json({ data: await findUserByUid(uid) });
}

// Creates the login in Firebase, then the profile in MySQL
async function addStaff(req, res) {
  const { email } = emailSchema.parse(req.body);
  const { password } = passwordSchema.parse(req.body);
  const form = staffSchema.parse(req.body);

  if (form.role === 'department_head' && !form.departmentId) {
    throw new ApiError(400, 'Please select a valid department.');
  }

  let account;
  try {
    account = await firebaseAuth.createUser({ email, password });
    await transaction(async (connection) => {
      await connection.query(
        `INSERT INTO users
           (firebase_uid, full_name, email, employee_id, role, department_id, designation, phone, approval_status)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'approved')`,
        [
          account.uid,
          form.fullName,
          email,
          form.employeeId,
          form.role,
          form.role === 'department_head' ? form.departmentId : null,
          form.designation,
          form.phone,
        ]
      );
      await addAuditLog(connection, {
        userId: req.user.id,
        action: 'STAFF_ADDED',
        targetType: 'user',
        targetId: account.uid,
        details: { email, role: form.role },
      });
    });
  } catch (error) {
    if (account) await firebaseAuth.deleteUser(account.uid);
    if (error.code === 'ER_NO_REFERENCED_ROW_2') throw new ApiError(400, 'Please select a valid department.');
    if (error.code !== 'ER_DUP_ENTRY' && error.code !== 'auth/email-already-exists') throw error;
    throw new ApiError(409, 'This email or Employee ID is already registered.');
  }

  res.status(201).json({ data: await findUserByUid(account.uid) });
}

module.exports = {
  getUsers,
  approveFaculty,
  rejectFaculty,
  changeStatus,
  changeDepartment,
  resetPassword,
  changeStaffEmail,
  addStaff,
};
