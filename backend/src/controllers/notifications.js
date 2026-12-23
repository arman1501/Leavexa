const { z } = require('zod');
const pool = require('../config/database');
const { ApiError } = require('../middleware/errors');

// token is the id that Firebase Messaging gave to the phone
const deviceSchema = z.object({
  token: z.string('The phone id is missing.').min(1, 'The phone id is missing.').max(500),
});

async function getNotifications(req, res) {
  const [rows] = await pool.query(
    `SELECT id, request_id AS relatedApplicationId, type, title, body,
            is_read AS isRead, created_at AS createdAt
     FROM notifications WHERE user_id = ? ORDER BY id DESC LIMIT 100`,
    [req.user.id]
  );
  res.json({ data: rows.map((row) => ({ ...row, isRead: Boolean(row.isRead) })) });
}

async function markAsRead(req, res) {
  const [result] = await pool.query(
    'UPDATE notifications SET is_read = TRUE WHERE id = ? AND user_id = ?',
    [req.params.id, req.user.id]
  );
  if (result.affectedRows === 0) throw new ApiError(404, 'Notification not found.');
  res.json({ data: { isRead: true } });
}

// A phone belongs to the user who logged in on it last
async function addDevice(req, res) {
  const { token } = deviceSchema.parse(req.body);
  await pool.query(
    `INSERT INTO device_tokens (user_id, token) VALUES (?, ?) AS new
     ON DUPLICATE KEY UPDATE user_id = new.user_id`,
    [req.user.id, token]
  );
  res.status(201).json({ data: { saved: true } });
}

async function removeDevice(req, res) {
  const { token } = deviceSchema.parse(req.body);
  await pool.query('DELETE FROM device_tokens WHERE token = ? AND user_id = ?', [token, req.user.id]);
  res.json({ data: { removed: true } });
}

module.exports = { getNotifications, markAsRead, addDevice, removeDevice };
