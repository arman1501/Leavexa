const { ApiError } = require('../middleware/errors');

// Always lock the person first, so two changes to one balance never mix
async function lockPerson(connection, userId) {
  await connection.query('SELECT id FROM users WHERE id = ? FOR UPDATE', [userId]);
}

// Adds the yearly days once for each leave type. Existing rows are not changed
async function createYearBalances(connection, userId, year) {
  await lockPerson(connection, userId);
  await connection.query(
    `INSERT IGNORE INTO leave_balances (user_id, leave_type_id, year, total_days)
     SELECT ?, id, ?, default_days FROM leave_types WHERE is_active = TRUE`,
    [userId, year]
  );
}

// Pending and remaining days are calculated, not saved.
// An approved sick leave stays pending until the joining date is confirmed
async function getBalances(connection, userId, year) {
  const [rows] = await connection.query(
    `SELECT b.leave_type_id AS leaveTypeId, t.name AS leaveTypeName, b.year,
            b.total_days AS total, b.used_days AS used,
            CAST(COALESCE(SUM(COALESCE(l.approved_days, l.requested_days)), 0) AS SIGNED) AS pending,
            b.total_days - b.used_days AS remaining
     FROM leave_balances b
     JOIN leave_types t ON t.id = b.leave_type_id
     LEFT JOIN leave_requests l
       ON l.user_id = b.user_id AND l.leave_type_id = b.leave_type_id
       AND YEAR(l.start_date) = b.year
       AND (l.status IN ('pending', 'forwarded') OR (l.status = 'approved' AND l.approved_days IS NULL))
     WHERE b.user_id = ? AND b.year = ?
     GROUP BY b.id
     ORDER BY t.name`,
    [userId, year]
  );
  return rows;
}

// Makes the days taken for this leave equal to newDays:
// first time = deduct, 0 = restore, any other change = adjust
async function changeBalance(connection, leave, newDays) {
  const year = leave.start_date.slice(0, 4);

  await lockPerson(connection, leave.user_id);
  const [[balance]] = await connection.query(
    `SELECT id, total_days, used_days FROM leave_balances
     WHERE user_id = ? AND leave_type_id = ? AND year = ? FOR UPDATE`,
    [leave.user_id, leave.leave_type_id, year]
  );

  const before = balance.total_days - balance.used_days;
  let change = newDays - leave.deducted_days;
  if (change > before) {
    if (!needsJoiningDate(leave)) {
      throw new ApiError(409, `Insufficient leave balance: ${before} day(s) left, ${change} requested.`);
    }
    // A late return can be longer than the balance. Only the days left are taken
    change = before;
  }
  if (change === 0) return;

  let action = 'adjust';
  if (leave.deducted_days === 0) action = 'deduct';
  if (newDays === 0) action = 'restore';

  await connection.query('UPDATE leave_balances SET used_days = used_days + ? WHERE id = ?', [change, balance.id]);
  await connection.query('UPDATE leave_requests SET deducted_days = deducted_days + ? WHERE id = ?', [change, leave.id]);

  const [[history]] = await connection.query(
    'SELECT COUNT(*) AS count FROM balance_history WHERE request_id = ? AND action = ?',
    [leave.id, action]
  );
  await connection.query(
    `INSERT INTO balance_history
       (user_id, leave_type_id, request_id, action, correction_no,
        previous_balance, deducted_days, restored_days, new_balance)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [
      leave.user_id,
      leave.leave_type_id,
      leave.id,
      action,
      action === 'adjust' ? history.count : 0,
      before,
      Math.max(change, 0),
      Math.max(-change, 0),
      before - change,
    ]
  );
}

// Admin changed the yearly days: this year and later years get the new total
async function changeYearlyDays(connection, leaveTypeId, days) {
  const thisYear = new Date().getFullYear();
  const [balances] = await connection.query(
    `SELECT id, user_id, total_days, used_days FROM leave_balances
     WHERE leave_type_id = ? AND year >= ? AND total_days <> ? FOR UPDATE`,
    [leaveTypeId, thisYear, days]
  );

  for (const balance of balances) {
    if (balance.used_days > days) {
      throw new ApiError(409, `A faculty member has already used ${balance.used_days} days of this leave.`);
    }
    const change = days - balance.total_days;
    const before = balance.total_days - balance.used_days;

    await connection.query('UPDATE leave_balances SET total_days = ? WHERE id = ?', [days, balance.id]);
    await connection.query(
      `INSERT INTO balance_history
         (user_id, leave_type_id, action, previous_balance, deducted_days, restored_days, new_balance)
       VALUES (?, ?, 'adjust', ?, ?, ?, ?)`,
      [balance.user_id, leaveTypeId, before, Math.max(-change, 0), Math.max(change, 0), before + change]
    );
  }
}

// The real length of a sick leave is known only when the person joins again
function needsJoiningDate(leave) {
  return leave.leave_type_id === 'medical' && !leave.is_half_day;
}

module.exports = {
  lockPerson,
  createYearBalances,
  getBalances,
  changeBalance,
  changeYearlyDays,
  needsJoiningDate,
};
