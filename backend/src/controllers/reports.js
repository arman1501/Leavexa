const pool = require('../config/database');

async function getLeaveReport(req, res) {
  const year = Number(req.query.year) || new Date().getFullYear();
  const [rows] = await pool.query(
    `SELECT d.name AS departmentName, t.name AS leaveTypeName, l.status,
            COUNT(*) AS requests, CAST(SUM(COALESCE(l.approved_days, l.requested_days)) AS SIGNED) AS days
     FROM leave_requests l
     JOIN departments d ON d.id = l.department_id
     JOIN leave_types t ON t.id = l.leave_type_id
     WHERE YEAR(l.start_date) = ?
     GROUP BY d.id, t.id, l.status
     ORDER BY d.name, t.name, l.status`,
    [year]
  );
  res.json({ data: rows });
}

async function getAuditLogs(req, res) {
  const [rows] = await pool.query(
    `SELECT a.id, u.full_name AS userName, u.role AS userRole, a.action,
            a.target_type AS targetType, a.target_id AS targetId,
            target.full_name AS targetName, a.details, a.created_at AS createdAt
     FROM audit_logs a
     LEFT JOIN users u ON u.id = a.user_id
     LEFT JOIN users target ON a.target_type = 'user' AND target.firebase_uid = a.target_id
     ORDER BY a.id DESC LIMIT 200`
  );
  res.json({ data: rows });
}

module.exports = { getLeaveReport, getAuditLogs };
