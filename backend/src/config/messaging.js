const { getMessaging } = require('firebase-admin/messaging');
require('./firebase');

module.exports = getMessaging();
