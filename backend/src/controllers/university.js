const { z } = require('zod');
const pool = require('../config/database');
const transaction = require('../config/transaction');
const { ApiError } = require('../middleware/errors');
const { addAuditLog } = require('../models/audit');
const { changeYearlyDays } = require('../models/balance');

const departmentSchema = z.object({
  name: z.string().trim().min(3, 'Please enter the department name.').max(120, 'The name is too long.'),
  shortCode: z
    .string()
    .trim()
    .toUpperCase()
    .regex(/^[A-Z]{2,10}$/, 'The short code must be 2 to 10 letters.'),
});
const daysSchema = z.object({
  defaultDays: z.int('Please enter the yearly days.').min(0, 'Days cannot be negative.').max(365, 'Days cannot be more than 365.'),
});
const settingSchema = z.object({ value: z.record(z.string(), z.string().trim().max(500)) });

async function getDepartments(req, res) {
  const [rows] = await pool.query(
    'SELECT id, name, short_code AS shortCode FROM departments WHERE is_active = TRUE ORDER BY name'
  );
  res.json({ data: rows });
}

async function addDepartment(req, res) {
  const { name, shortCode } = departmentSchema.parse(req.body);
  const id = `dept_${shortCode.toLowerCase()}`;

  await saveDepartment('INSERT INTO departments (name, short_code, id) VALUES (?, ?, ?)', [name, shortCode, id]);
  await addLog(req, 'DEPARTMENT_ADDED', 'department', id, { name, shortCode });
  res.status(201).json({ data: { id, name, shortCode } });
}

async function updateDepartment(req, res) {
  const { name, shortCode } = departmentSchema.parse(req.body);
  const { id } = req.params;

  await saveDepartment('UPDATE departments SET name = ?, short_code = ? WHERE id = ?', [name, shortCode, id]);
  await addLog(req, 'DEPARTMENT_UPDATED', 'department', id, { name, shortCode });
  res.json({ data: { id, name, shortCode } });
}

async function saveDepartment(sql, values) {
  try {
    const [result] = await pool.query(sql, values);
    if (result.affectedRows === 0) throw new ApiError(404, 'Department not found.');
  } catch (error) {
    if (error.code !== 'ER_DUP_ENTRY') throw error;
    throw new ApiError(409, 'This department name or short code is already used.');
  }
}

async function getLeaveTypes(req, res) {
  const [rows] = await pool.query(
    `SELECT id, name, code, default_days AS defaultDays, requires_document AS requiresDocument
     FROM leave_types WHERE is_active = TRUE ORDER BY name`
  );
  res.json({ data: rows.map((row) => ({ ...row, requiresDocument: Boolean(row.requiresDocument) })) });
}

async function updateLeaveType(req, res) {
  const { defaultDays } = daysSchema.parse(req.body);
  const { id } = req.params;

  await transaction(async (connection) => {
    // Approvals lock the person first, so this does the same
    await connection.query(`SELECT id FROM users WHERE role = 'faculty' FOR UPDATE`);

    const [result] = await connection.query('UPDATE leave_types SET default_days = ? WHERE id = ?', [
      defaultDays,
      id,
    ]);
    if (result.affectedRows === 0) throw new ApiError(404, 'Leave type not found.');

    await changeYearlyDays(connection, id, defaultDays);
    await addAuditLog(connection, {
      userId: req.user.id,
      action: 'LEAVE_TYPE_UPDATED',
      targetType: 'leave_type',
      targetId: id,
      details: { defaultDays },
    });
  });
  res.json({ data: { id, defaultDays } });
}

async function getSettings(req, res) {
  const [rows] = await pool.query('SELECT name, value FROM settings');
  res.json({ data: Object.fromEntries(rows.map((row) => [row.name, row.value])) });
}

async function updateSetting(req, res) {
  const { value } = settingSchema.parse(req.body);
  const { name } = req.params;

  // Changes only the fields that were sent
  const [result] = await pool.query(
    'UPDATE settings SET value = JSON_MERGE_PATCH(value, ?) WHERE name = ?',
    [JSON.stringify(value), name]
  );
  if (result.affectedRows === 0) throw new ApiError(404, 'Setting not found.');

  await addLog(req, 'SETTING_UPDATED', 'setting', name, value);
  res.json({ data: value });
}

function addLog(req, action, targetType, targetId, details) {
  return addAuditLog(pool, { userId: req.user.id, action, targetType, targetId, details });
}

module.exports = {
  getDepartments,
  addDepartment,
  updateDepartment,
  getLeaveTypes,
  updateLeaveType,
  getSettings,
  updateSetting,
};
