const pool = require('../config/database');
const messaging = require('../config/messaging');

// Saves one notification for each user, then shows it on their phones.
// It runs after the work is saved, so a problem here never undoes an approval
async function notify(userIds, { key, type, title, body, leaveId = null }) {
  if (userIds.length === 0) return;
  try {
    const rows = userIds.map((id) => [id, leaveId, `${key}-${id}`, type, title, body.slice(0, 500)]);
    // event_key is unique, so the same event is never saved twice
    const [result] = await pool.query(
      'INSERT IGNORE INTO notifications (user_id, request_id, event_key, type, title, body) VALUES ?',
      [rows]
    );
    if (result.affectedRows === 0) return;
  } catch (error) {
    return console.error('Notification not saved:', error.message);
  }
  // Nobody waits for Firebase, so a slow internet does not slow the app
  sendPush(userIds, { type, title, body, leaveId }).catch((error) =>
    console.error('Push not sent:', error.message)
  );
}

async function sendPush(userIds, { type, title, body, leaveId }) {
  const [phones] = await pool.query('SELECT token FROM device_tokens WHERE user_id IN (?) LIMIT 500', [userIds]);
  if (phones.length === 0) return;

  const fids = phones.map((phone) => phone.token);
  const { responses } = await messaging.sendEachForMulticast({
    fids,
    notification: { title, body },
    data: { type, relatedApplicationId: leaveId ? String(leaveId) : '' },
    android: { priority: 'high', notification: { channelId: 'leavexa_high_importance_channel' } },
  });

  // The app was removed from these phones
  const removed = fids.filter((_, i) => responses[i].error?.code === 'messaging/installation-id-not-registered');
  if (removed.length > 0) await pool.query('DELETE FROM device_tokens WHERE token IN (?)', [removed]);
}

async function findStaffIds(role, departmentId = null) {
  const [rows] = await pool.query(
    `SELECT id FROM users
     WHERE role = ? AND is_active = TRUE AND (? IS NULL OR department_id = ?)`,
    [role, departmentId, departmentId]
  );
  return rows.map((row) => row.id);
}

module.exports = { notify, findStaffIds };
