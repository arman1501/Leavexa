const { z } = require('zod');
const pool = require('../config/database');
const { saveFile, deleteFile } = require('../config/files');
const { fullName, employeeId, mobile } = require('../models/rules');
const { notify, findStaffIds } = require('../models/notification');
const { findUserByUid, createFaculty } = require('../models/user');

const registerSchema = z.object({
  fullName,
  employeeId,
  phone: mobile,
  departmentId: z.string().min(1, 'Please select a valid department.'),
  designation: z.enum(
    ['Associate Professor', 'Assistant Professor', 'Lecturer', 'Adjunct Lecturer'],
    'Please select a valid designation.'
  ),
});

const profileSchema = z.object({
  fullName,
  // An empty phone is saved as NULL
  phone: mobile.or(z.literal('').transform(() => null)),
  office: z.string().trim().max(80, 'The office is too long.').default(''),
  designation: z
    .string()
    .trim()
    .min(2, 'Please enter your designation.')
    .max(80, 'The designation is too long.')
    .optional(),
});

const photoSchema = z.object({ file: z.string('Please choose a photo.').min(1, 'Please choose a photo.') });

async function register(req, res) {
  const { uid, email, email_verified } = req.firebaseUser;

  // A made-up email never gets the link, so it never becomes an account
  if (!email_verified) {
    return res.status(403).json({ error: 'Please open the link we sent to your email first.' });
  }

  const form = registerSchema.parse(req.body);

  const [departments] = await pool.query(
    'SELECT id FROM departments WHERE id = ? AND is_active = TRUE',
    [form.departmentId]
  );
  if (departments.length === 0) {
    return res.status(400).json({ error: 'Please select a valid department.' });
  }

  try {
    await createFaculty({ ...form, uid, email: email.toLowerCase() });
  } catch (error) {
    if (error.code !== 'ER_DUP_ENTRY') throw error;

    const message = error.message.includes('employee_id')
      ? 'This Employee ID is already registered.'
      : 'This email is already registered.';
    return res.status(409).json({ error: message });
  }

  const user = await findUserByUid(uid);
  await notify(await findStaffIds('admin'), {
    key: `registration-${user.id}`,
    type: 'registration_new',
    title: 'New Faculty Registration',
    body: `${user.fullName} (${user.departmentName}) has registered and is awaiting administrator approval.`,
  });
  res.status(201).json({ data: user });
}

function getProfile(req, res) {
  res.json({ data: req.user });
}

async function updateProfile(req, res) {
  const { user } = req;
  const { fullName, phone, office, designation } = profileSchema.parse(req.body);
  // The designation of a faculty member comes from the registration
  const newDesignation = user.role === 'faculty' ? user.designation : designation || user.designation;

  await pool.query('UPDATE users SET full_name = ?, phone = ?, office = ?, designation = ? WHERE id = ?', [
    fullName,
    phone,
    office,
    newDesignation,
    user.id,
  ]);
  res.json({ data: await findUserByUid(user.uid) });
}

async function savePhoto(req, res) {
  const { file } = photoSchema.parse(req.body);
  const photo = await saveFile('photos', file, ['jpg', 'png']);
  await changePhoto(req.user, `/uploads/${photo.path}`);
  res.json({ data: await findUserByUid(req.user.uid) });
}

async function removePhoto(req, res) {
  await changePhoto(req.user, null);
  res.json({ data: await findUserByUid(req.user.uid) });
}

async function changePhoto(user, photoUrl) {
  await pool.query('UPDATE users SET photo_url = ? WHERE id = ?', [photoUrl, user.id]);
  if (user.photoUrl) await deleteFile(user.photoUrl.replace('/uploads/', ''));
}

module.exports = { register, getProfile, updateProfile, savePhoto, removePhoto };
