const pool = require('../config/database');
const transaction = require('../config/transaction');
const { createYearBalances, getBalances } = require('../models/balance');

async function getMyBalances(req, res) {
  const year = new Date().getFullYear();
  const balances = await transaction(async (connection) => {
    await createYearBalances(connection, req.user.id, year);
    return getBalances(connection, req.user.id, year);
  });
  res.json({ data: balances });
}

async function getHistory(req, res) {
  const [rows] = await pool.query(
    `SELECT h.id, h.request_id AS requestId, t.name AS leaveTypeName, h.action,
            h.previous_balance AS previousBalance, h.deducted_days AS deductedDays,
            h.restored_days AS restoredDays, h.new_balance AS newBalance,
            h.created_at AS createdAt
     FROM balance_history h
     JOIN leave_types t ON t.id = h.leave_type_id
     WHERE h.user_id = ?
     ORDER BY h.id DESC`,
    [req.user.id]
  );
  res.json({ data: rows });
}

module.exports = { getMyBalances, getHistory };
