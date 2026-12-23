const pool = require('../config/database');
const { getBalances } = require('./balance');

const selectLeave = `
  SELECT l.id, l.user_id AS userId, u.firebase_uid AS applicantUid, u.full_name AS applicantName,
         u.employee_id AS applicantEmployeeId, u.designation AS applicantDesignation,
         u.email AS applicantEmail, u.phone AS applicantPhone, u.office AS applicantOffice,
         u.photo_url AS applicantPhoto,
         l.department_id AS departmentId, d.name AS departmentName, d.short_code AS departmentCode,
         l.leave_type_id AS leaveTypeId, t.name AS leaveTypeName,
         l.start_date AS startDate, l.end_date AS endDate,
         l.expected_return_date AS expectedReturnDate, l.joining_date AS joiningDate,
         l.joining_submitted_at AS joiningSubmittedAt, l.joining_confirmed_at AS joiningConfirmedAt,
         joiningUser.full_name AS joiningConfirmedBy,
         l.requested_days AS requestedDays, COALESCE(l.approved_days, l.requested_days) AS totalDays,
         l.approved_days AS finalDays, l.deducted_days AS deductedDays, l.is_half_day AS isHalfDay,
         l.reason, l.status, l.submitted_at AS appliedAt, l.final_approved_at AS finalApprovedAt,
         head.comment AS headComment, head.created_at AS headActionAt,
         headUser.full_name AS headName,
         registrar.comment AS registrarComment, registrar.created_at AS registrarActionAt,
         registrarUser.full_name AS registrarName,
         doc.file_name AS documentName, doc.file_size AS documentSize,
         l.cancelled_at AS cancelledAt, l.cancel_reason AS cancelReason
  FROM leave_requests l
  JOIN users u ON u.id = l.user_id
  JOIN departments d ON d.id = l.department_id
  JOIN leave_types t ON t.id = l.leave_type_id
  LEFT JOIN users joiningUser ON joiningUser.id = l.joining_confirmed_by
  LEFT JOIN documents doc ON doc.request_id = l.id
  LEFT JOIN leave_approvals head ON head.request_id = l.id AND head.step = 'department_head'
  LEFT JOIN users headUser ON headUser.id = head.reviewer_id
  LEFT JOIN leave_approvals registrar ON registrar.request_id = l.id AND registrar.step = 'registrar'
  LEFT JOIN users registrarUser ON registrarUser.id = registrar.reviewer_id`;

const toLeave = (row) => ({ ...row, isHalfDay: Boolean(row.isHalfDay) });

// Decides which requests each role is allowed to see
function visibleTo(user) {
  switch (user.role) {
    case 'faculty':
      return { where: 'l.user_id = ?', values: [user.id] };
    case 'department_head':
      return { where: 'l.department_id = ?', values: [user.departmentId] };
    case 'registrar':
      return {
        where: `(l.status IN ('forwarded', 'approved', 'rejected') OR l.final_approved_at IS NOT NULL)`,
        values: [],
      };
    case 'admin':
      return { where: 'TRUE', values: [] };
  }
}

async function listLeaves(user) {
  const { where, values } = visibleTo(user);
  const [rows] = await pool.query(
    `${selectLeave} WHERE ${where} ORDER BY l.submitted_at DESC, l.id DESC`,
    values
  );
  return rows.map(toLeave);
}

async function findLeave(user, id) {
  const { where, values } = visibleTo(user);
  const [rows] = await pool.query(`${selectLeave} WHERE ${where} AND l.id = ?`, [...values, id]);
  if (!rows[0]) return undefined;

  const leave = toLeave(rows[0]);
  const balances = await getBalances(pool, leave.userId, leave.startDate.slice(0, 4));
  return { ...leave, balance: balances.find((item) => item.leaveTypeId === leave.leaveTypeId) };
}

// Other requests for the same row wait here until the transaction ends
async function lockLeave(connection, id) {
  const [rows] = await connection.query('SELECT * FROM leave_requests WHERE id = ? FOR UPDATE', [id]);
  return rows[0];
}

async function findOverlap(connection, { userId, leaveId = 0, startDate, endDate }) {
  const [rows] = await connection.query(
    `SELECT start_date, end_date FROM leave_requests
     WHERE user_id = ? AND id <> ? AND status IN ('pending', 'forwarded', 'approved')
       AND start_date <= ? AND end_date >= ?`,
    [userId, leaveId, endDate, startDate]
  );
  return rows[0];
}

module.exports = { listLeaves, findLeave, lockLeave, findOverlap };
