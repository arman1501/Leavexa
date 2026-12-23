async function addAuditLog(connection, { userId, action, targetType, targetId, details }) {
  await connection.query(
    `INSERT INTO audit_logs (user_id, action, target_type, target_id, details)
     VALUES (?, ?, ?, ?, ?)`,
    [userId, action, targetType, targetId, JSON.stringify(details || {})]
  );
}

module.exports = { addAuditLog };
