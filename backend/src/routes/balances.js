const express = require('express');
const { requireLogin, allowRoles } = require('../middleware/auth');
const { getMyBalances, getHistory } = require('../controllers/balances');

const router = express.Router();

router.use(requireLogin, allowRoles('faculty'));

router.get('/', getMyBalances);
router.get('/history', getHistory);

module.exports = router;
