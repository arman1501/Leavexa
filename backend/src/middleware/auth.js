const firebaseAuth = require('../config/firebase');
const { findUserByUid } = require('../models/user');

async function verifyToken(req, res, next) {
  const [type, token] = (req.headers.authorization || '').split(' ');

  if (type !== 'Bearer' || !token) {
    return res.status(401).json({ error: 'Please log in first.' });
  }

  try {
    // true also refuses a login that was ended by a password reset
    req.firebaseUser = await firebaseAuth.verifyIdToken(token, true);
  } catch {
    return res.status(401).json({ error: 'Your session has expired. Please log in again.' });
  }

  next();
}

async function loadUser(req, res, next) {
  const user = await findUserByUid(req.firebaseUser.uid);

  if (!user) {
    return res.status(404).json({ error: 'No Leavexa account found. Please register first.' });
  }

  // Staff accounts log in with their fixed password, never with Google
  const provider = req.firebaseUser.firebase.sign_in_provider;
  if (user.role !== 'faculty' && provider !== 'password') {
    return res.status(403).json({ error: 'Please log in with your email and password.' });
  }

  req.user = user;
  next();
}

function requireApproved(req, res, next) {
  const { approvalStatus, isActive } = req.user;

  if (approvalStatus === 'pending') {
    return res.status(403).json({ error: 'Your account is pending admin approval.' });
  }
  if (approvalStatus === 'rejected') {
    return res.status(403).json({ error: 'Your registration has been rejected.' });
  }
  if (!isActive) {
    return res.status(403).json({ error: 'Your account has been deactivated.' });
  }
  next();
}

function allowRoles(...roles) {
  return (req, res, next) => {
    if (!roles.includes(req.user.role)) {
      return res.status(403).json({ error: 'You do not have permission to do this.' });
    }
    next();
  };
}

// Every protected route starts with these three checks
const requireLogin = [verifyToken, loadUser, requireApproved];

module.exports = { verifyToken, loadUser, requireLogin, allowRoles };
