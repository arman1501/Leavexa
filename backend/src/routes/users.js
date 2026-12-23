const express = require('express');
const { requireLogin, allowRoles } = require('../middleware/auth');
const users = require('../controllers/users');

const router = express.Router();
const adminOnly = allowRoles('admin');

router.use(requireLogin);

router.get('/', allowRoles('admin', 'department_head'), users.getUsers);
router.post('/staff', adminOnly, users.addStaff);
router.patch('/:uid/approve', adminOnly, users.approveFaculty);
router.patch('/:uid/reject', adminOnly, users.rejectFaculty);
router.patch('/:uid/status', adminOnly, users.changeStatus);
router.patch('/:uid/department', adminOnly, users.changeDepartment);
router.patch('/:uid/password', adminOnly, users.resetPassword);
router.patch('/:uid/email', adminOnly, users.changeStaffEmail);

module.exports = router;
