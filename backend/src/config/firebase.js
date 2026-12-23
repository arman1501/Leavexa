require('dotenv').config({ quiet: true });
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

// Reads the key file named in GOOGLE_APPLICATION_CREDENTIALS
initializeApp({ credential: applicationDefault() });

module.exports = getAuth();
