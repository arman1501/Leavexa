const express = require('express');
const { requireLogin, allowRoles } = require('../middleware/auth');
const university = require('../controllers/university');

const router = express.Router();
const adminOnly = [requireLogin, allowRoles('admin')];

// The Register screen needs this list before login
router.get('/departments', university.getDepartments);
router.post('/departments', adminOnly, university.addDepartment);
router.put('/departments/:id', adminOnly, university.updateDepartment);

router.get('/leave-types', requireLogin, university.getLeaveTypes);
router.put('/leave-types/:id', adminOnly, university.updateLeaveType);

router.get('/settings', requireLogin, university.getSettings);
router.put('/settings/:name', adminOnly, university.updateSetting);

module.exports = router;
