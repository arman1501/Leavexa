const pool = require('../config/database');

const selectUser = `
  SELECT u.id, u.firebase_uid AS uid, u.full_name AS fullName, u.email,
         u.employee_id AS employeeId, u.role, u.department_id AS departmentId,
         d.name AS departmentName, d.short_code AS departmentCode, u.designation, u.phone, u.office,
         u.photo_url AS photoUrl, u.appointment_date AS appointmentDate,
         u.approval_status AS approvalStatus, u.is_active AS isActive,
         u.rejection_reason AS rejectionReason, u.created_at AS createdAt
  FROM users u
  LEFT JOIN departments d ON d.id = u.department_id`;

const toUser = (row) => ({ ...row, isActive: Boolean(row.isActive) });

async function findUserByUid(uid) {
  const [rows] = await pool.query(`${selectUser} WHERE u.firebase_uid = ?`, [uid]);
  return rows[0] && toUser(rows[0]);
}

async function listUsers() {
  const [rows] = await pool.query(`${selectUser} ORDER BY u.created_at DESC`);
  return rows.map(toUser);
}

async function listFacultyOfDepartment(departmentId) {
  const [rows] = await pool.query(
    `${selectUser}
     WHERE u.role = 'faculty' AND u.approval_status = 'approved' AND u.department_id = ?
     ORDER BY u.full_name`,
    [departmentId]
  );
  return rows.map(toUser);
}

async function createFaculty(user) {
  await pool.query(
    `INSERT INTO users
       (firebase_uid, full_name, email, employee_id, department_id, designation, phone)
     VALUES (?, ?, ?, ?, ?, ?, ?)`,
    [
      user.uid,
      user.fullName,
      user.email,
      user.employeeId,
      user.departmentId,
      user.designation,
      user.phone,
    ]
  );
}

module.exports = { findUserByUid, listUsers, listFacultyOfDepartment, createFaculty };
