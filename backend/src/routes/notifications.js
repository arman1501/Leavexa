const express = require('express');
const { verifyToken, loadUser, requireLogin } = require('../middleware/auth');
const notifications = require('../controllers/notifications');

const router = express.Router();

// A pending user may save the phone too, to hear about the approval
router.post('/device', verifyToken, loadUser, notifications.addDevice);
router.delete('/device', verifyToken, loadUser, notifications.removeDevice);

router.use(requireLogin);

router.get('/', notifications.getNotifications);
router.patch('/:id/read', notifications.markAsRead);

module.exports = router;
