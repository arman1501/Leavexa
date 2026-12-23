const express = require('express');
const { requireLogin, allowRoles } = require('../middleware/auth');
const leaves = require('../controllers/leaves');

const router = express.Router();

router.use(requireLogin);

router.get('/', leaves.getLeaves);
router.get('/:id', leaves.getLeave);
router.get('/:id/document', leaves.getDocument);
router.post('/', allowRoles('faculty'), leaves.applyLeave);
router.patch('/:id/forward', allowRoles('department_head'), leaves.forwardLeave);
router.patch('/:id/approve', allowRoles('registrar'), leaves.approveLeave);
router.patch('/:id/reject', allowRoles('department_head', 'registrar'), leaves.rejectLeave);
router.patch('/:id/cancel', allowRoles('faculty'), leaves.cancelLeave);
router.patch('/:id/joining', allowRoles('faculty'), leaves.submitJoiningDate);
router.patch('/:id/joining/confirm', allowRoles('department_head'), leaves.confirmJoiningDate);

module.exports = router;
