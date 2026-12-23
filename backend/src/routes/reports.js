const express = require('express');
const { requireLogin, allowRoles } = require('../middleware/auth');
const { getLeaveReport, getAuditLogs } = require('../controllers/reports');

const router = express.Router();

router.get('/reports/leaves', requireLogin, allowRoles('registrar', 'admin'), getLeaveReport);
router.get('/audit-logs', requireLogin, allowRoles('admin'), getAuditLogs);

module.exports = router;
