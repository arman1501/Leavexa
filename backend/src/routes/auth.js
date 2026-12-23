const express = require('express');
const { verifyToken, loadUser, requireLogin } = require('../middleware/auth');
const { register, getProfile, updateProfile, savePhoto, removePhoto } = require('../controllers/auth');

const router = express.Router();

router.post('/register', verifyToken, register);
router.get('/me', verifyToken, loadUser, getProfile);
router.put('/me', requireLogin, updateProfile);
router.put('/me/photo', requireLogin, savePhoto);
router.delete('/me/photo', requireLogin, removePhoto);

module.exports = router;
