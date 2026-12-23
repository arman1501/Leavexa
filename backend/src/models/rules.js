const { z } = require('zod');

// Form rules that more than one API uses
const fullName = z.string().trim().min(2, 'Full name is too short.').max(100, 'Full name is too long.');
const employeeId = z
  .string()
  .trim()
  .toUpperCase()
  .regex(/^[A-Z0-9_-]{3,30}$/, 'Please enter a valid Employee ID.');
const mobile = z
  .string()
  .trim()
  .regex(/^01[3-9][0-9]{8}$/, 'Please enter an 11-digit mobile number.');

module.exports = { fullName, employeeId, mobile };
