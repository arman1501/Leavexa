const { z } = require('zod');
const pool = require('../config/database');
const { uploads, saveFile } = require('../config/files');
const transaction = require('../config/transaction');
const { ApiError } = require('../middleware/errors');
const { addAuditLog } = require('../models/audit');
const { tellAboutLeave } = require('../models/leave-news');
const { listLeaves, findLeave, lockLeave, findOverlap } = require('../models/leave');
const {
  lockPerson,
  createYearBalances,
  getBalances,
  changeBalance,
  needsJoiningDate,
} = require('../models/balance');

const ONE_DAY = 24 * 60 * 60 * 1000;

const today = () => new Date().toLocaleDateString('en-CA', { timeZone: 'Asia/Dhaka' });

const countDays = (start, end) => (Date.parse(end) - Date.parse(start)) / ONE_DAY + 1;
const dayBefore = (date) => new Date(Date.parse(date) - ONE_DAY).toISOString().slice(0, 10);

const leaveSchema = z
  .object({
    leaveTypeId: z.string('Please select a leave type.').min(1, 'Please select a leave type.'),
    startDate: z.iso.date('Please select a valid start date.'),
    endDate: z.iso.date('Please select a valid end date.').optional(),
    expectedReturnDate: z.iso.date('Please select a valid return date.').optional(),
    isHalfDay: z.boolean().default(false),
    reason: z
      .string('Please write the reason.')
      .trim()
      .min(1, 'Please write the reason.')
      .max(2000, 'The reason is too long.'),
    document: z.object({ fileName: z.string().trim().min(1).max(255), file: z.string().min(1) }).optional(),
  })
  .transform((form) => {
    // A sick leave ends the day before the return. That date is only an estimate
    if (form.leaveTypeId !== 'medical' || form.isHalfDay) return { ...form, expectedReturnDate: undefined };
    const { expectedReturnDate } = form;
    return { ...form, endDate: expectedReturnDate && dayBefore(expectedReturnDate) };
  })
  .refine((form) => form.endDate, 'Please select the end date, or the expected return date for a sick leave.')
  .refine((form) => form.endDate >= form.startDate, 'The end date cannot be before the start date.')
  .refine(
    (form) => !form.isHalfDay || form.startDate === form.endDate,
    'Half-day leave must start and end on the same date.'
  )
  .refine(
    (form) => Math.abs(form.startDate.slice(0, 4) - today().slice(0, 4)) <= 1,
    'Please select a date from last year, this year or next year.'
  );

const commentSchema = z.object({
  comment: z.string().trim().max(500, 'The comment is too long.').optional(),
});
const joiningSchema = z.object({ joiningDate: z.iso.date('Please select the joining date.') });
const cancelSchema = z.object({
  reason: z.string().trim().max(255, 'The reason is too long.').optional(),
});

async function getLeaves(req, res) {
  res.json({ data: await listLeaves(req.user) });
}

async function getLeave(req, res) {
  const leave = await findLeave(req.user, req.params.id);
  if (!leave) throw new ApiError(404, 'Leave request not found.');
  res.json({ data: leave });
}

async function applyLeave(req, res) {
  const form = leaveSchema.parse(req.body);
  const { user } = req;
  const year = Number(form.startDate.slice(0, 4));
  const days = countDays(form.startDate, form.endDate);

  const id = await transaction(async (connection) => {
    // Locks the person too, so two requests sent together are checked one by one
    await createYearBalances(connection, user.id, year);

    await refuseOverlap(connection, { userId: user.id, startDate: form.startDate, endDate: form.endDate });

    const balances = await getBalances(connection, user.id, year);
    const balance = balances.find((item) => item.leaveTypeId === form.leaveTypeId);
    if (!balance) throw new ApiError(400, 'Please select a valid leave type.');

    const available = Math.max(balance.remaining - balance.pending, 0);
    if (days > available) {
      throw new ApiError(
        409,
        `Insufficient leave balance: ${available} day(s) available after pending requests, ${days} requested.`
      );
    }

    const [result] = await connection.query(
      `INSERT INTO leave_requests
         (user_id, department_id, leave_type_id, start_date, end_date, expected_return_date,
          requested_days, is_half_day, reason)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        user.id,
        user.departmentId,
        form.leaveTypeId,
        form.startDate,
        form.endDate,
        form.expectedReturnDate,
        days,
        form.isHalfDay,
        form.reason,
      ]
    );
    if (form.document) await addDocument(connection, result.insertId, form.document);
    await addLeaveLog(connection, user, 'LEAVE_SUBMITTED', result.insertId);
    return result.insertId;
  });

  await answer(res.status(201), user, id, 'leave_submitted');
}

async function refuseOverlap(connection, dates) {
  const other = await findOverlap(connection, dates);
  if (other) {
    throw new ApiError(409, `These dates overlap your existing leave (${other.start_date} to ${other.end_date}).`);
  }
}

async function addDocument(connection, leaveId, { fileName, file }) {
  const saved = await saveFile('documents', file, ['pdf', 'jpg', 'png']);
  await connection.query(
    `INSERT INTO documents (request_id, file_name, storage_path, content_type, file_size)
     VALUES (?, ?, ?, ?, ?)`,
    [leaveId, fileName, saved.path, saved.contentType, saved.size]
  );
}

// Whoever may see the request may open its document
async function getDocument(req, res) {
  const leave = await findLeave(req.user, req.params.id);
  if (!leave?.documentName) throw new ApiError(404, 'Document not found.');

  const [[document]] = await pool.query(
    'SELECT storage_path, content_type FROM documents WHERE request_id = ?',
    [leave.id]
  );
  res.type(document.content_type);
  res.sendFile(document.storage_path, { root: uploads });
}

// The Head decides a pending request, the Registrar decides a forwarded one
async function decide(req, res, decision) {
  const { comment = null } = commentSchema.parse(req.body || {});
  const { user } = req;
  const { id } = req.params;
  const waitingStatus = user.role === 'department_head' ? 'pending' : 'forwarded';

  await transaction(async (connection) => {
    const leave = await lockLeave(connection, id);

    if (!leave || (user.role === 'department_head' && leave.department_id !== user.departmentId)) {
      throw new ApiError(404, 'Leave request not found.');
    }
    if (leave.status !== waitingStatus) {
      throw new ApiError(409, 'This request is not waiting for your decision.');
    }

    if (decision === 'approved') {
      // A sick leave gets its final days when the joining date is confirmed
      if (!needsJoiningDate(leave)) leave.approved_days = leave.requested_days;
      if (leave.approved_days) await changeBalance(connection, leave, leave.approved_days);
      await connection.query(
        'UPDATE leave_requests SET approved_days = ?, final_approved_at = NOW() WHERE id = ?',
        [leave.approved_days, id]
      );
    }

    await connection.query('UPDATE leave_requests SET status = ? WHERE id = ?', [decision, id]);
    await connection.query(
      'INSERT INTO leave_approvals (request_id, reviewer_id, step, decision, comment) VALUES (?, ?, ?, ?, ?)',
      [id, user.id, user.role, decision, comment]
    );
    await addLeaveLog(connection, user, `LEAVE_${decision.toUpperCase()}`, id);
  });

  await answer(res, user, id, `leave_${decision}`);
}

const forwardLeave = (req, res) => decide(req, res, 'forwarded');
const approveLeave = (req, res) => decide(req, res, 'approved');
const rejectLeave = (req, res) => decide(req, res, 'rejected');

async function cancelLeave(req, res) {
  const { reason = null } = cancelSchema.parse(req.body || {});
  const { user } = req;
  const { id } = req.params;

  await transaction(async (connection) => {
    const leave = await lockLeave(connection, id);

    if (!leave || leave.user_id !== user.id) {
      throw new ApiError(404, 'Leave request not found.');
    }
    if (leave.status === 'rejected' || leave.status === 'cancelled') {
      throw new ApiError(409, `This request is already ${leave.status}.`);
    }
    if (leave.joining_confirmed_at) {
      throw new ApiError(409, 'The joining date is already confirmed, so this leave cannot be cancelled.');
    }
    if (leave.status === 'approved') {
      if (leave.start_date <= today()) {
        throw new ApiError(409, 'This leave has already started, so it cannot be cancelled.');
      }
      await changeBalance(connection, leave, 0);
    }

    await connection.query(
      `UPDATE leave_requests SET status = 'cancelled', cancelled_at = NOW(), cancel_reason = ? WHERE id = ?`,
      [reason, id]
    );
    await addLeaveLog(connection, user, 'LEAVE_CANCELLED', id);
  });

  await answer(res, user, id, 'leave_cancelled');
}

// The faculty member writes the first day back at the university
async function submitJoiningDate(req, res) {
  const { joiningDate } = joiningSchema.parse(req.body);
  const { user } = req;
  const { id } = req.params;

  await transaction(async (connection) => {
    const leave = await lockLeave(connection, id);
    if (!leave || leave.user_id !== user.id) throw new ApiError(404, 'Leave request not found.');
    checkJoiningDate(leave, joiningDate);
    if (leave.joining_confirmed_at) {
      throw new ApiError(409, 'The joining date is already confirmed. Please ask your Department Head to correct it.');
    }

    await connection.query(
      'UPDATE leave_requests SET joining_date = ?, joining_submitted_at = NOW() WHERE id = ?',
      [joiningDate, id]
    );
    await addLeaveLog(connection, user, 'JOINING_SUBMITTED', id, { joiningDate });
  });

  await answer(res, user, id, 'joining_submitted');
}

// The Head confirms the date, or corrects it. This decides the final leave days
async function confirmJoiningDate(req, res) {
  const { joiningDate } = joiningSchema.parse(req.body);
  const { user } = req;
  const { id } = req.params;

  await transaction(async (connection) => {
    const leave = await lockLeave(connection, id);
    if (!leave || leave.department_id !== user.departmentId) throw new ApiError(404, 'Leave request not found.');
    checkJoiningDate(leave, joiningDate);
    if (leave.joining_confirmed_at && leave.joining_date === joiningDate) {
      throw new ApiError(409, 'This joining date is already confirmed.');
    }

    // The joining day itself is not a leave day
    const endDate = dayBefore(joiningDate);
    const days = countDays(leave.start_date, endDate);

    await lockPerson(connection, leave.user_id);
    await refuseOverlap(connection, { userId: leave.user_id, leaveId: leave.id, startDate: leave.start_date, endDate });
    if (leave.status === 'approved') await changeBalance(connection, leave, days);

    await connection.query(
      `UPDATE leave_requests
       SET joining_date = ?, end_date = ?, approved_days = ?, joining_confirmed_by = ?, joining_confirmed_at = NOW()
       WHERE id = ?`,
      [joiningDate, endDate, days, user.id, id]
    );
    await addLeaveLog(connection, user, 'JOINING_CONFIRMED', id, { joiningDate, days });
  });

  await answer(res, user, id, 'joining_confirmed');
}

function checkJoiningDate(leave, joiningDate) {
  if (!needsJoiningDate(leave)) throw new ApiError(400, 'Only a sick leave has a joining date.');
  if (leave.status === 'rejected' || leave.status === 'cancelled') {
    throw new ApiError(409, `This request is already ${leave.status}.`);
  }
  if (joiningDate <= leave.start_date) {
    throw new ApiError(400, 'The joining date must be after the first day of illness.');
  }
  if (joiningDate > today()) throw new ApiError(400, 'The joining date cannot be in the future.');
}

// Tells the right people about the step, then sends the request back to the app
async function answer(res, user, id, event) {
  const leave = await findLeave(user, id);
  await tellAboutLeave(event, leave);
  res.json({ data: leave });
}

function addLeaveLog(connection, user, action, id, details) {
  return addAuditLog(connection, { userId: user.id, action, targetType: 'leave_request', targetId: id, details });
}

module.exports = {
  getLeaves,
  getLeave,
  applyLeave,
  getDocument,
  forwardLeave,
  approveLeave,
  rejectLeave,
  cancelLeave,
  submitJoiningDate,
  confirmJoiningDate,
};
