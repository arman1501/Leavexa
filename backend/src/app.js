const path = require('node:path');
const express = require('express');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const authRoutes = require('./routes/auth');
const userRoutes = require('./routes/users');
const leaveRoutes = require('./routes/leaves');
const balanceRoutes = require('./routes/balances');
const notificationRoutes = require('./routes/notifications');
const universityRoutes = require('./routes/university');
const reportRoutes = require('./routes/reports');
const { uploads } = require('./config/files');
const { notFound, handleError } = require('./middleware/errors');

const app = express();

app.use(helmet());
// A 10 MB file becomes about 14 MB as base64 text
app.use(express.json({ limit: '15mb' }));
// Phones on the same Wi-Fi share one address, so the limit is for all of them
app.use(rateLimit({ windowMs: 15 * 60 * 1000, limit: 5000 }));

// Photo names are random. Leave documents are never opened from here
app.use('/uploads/photos', express.static(path.join(uploads, 'photos')));

app.use('/api', authRoutes);
app.use('/api', universityRoutes);
app.use('/api', reportRoutes);
app.use('/api/users', userRoutes);
app.use('/api/leaves', leaveRoutes);
app.use('/api/balances', balanceRoutes);
app.use('/api/notifications', notificationRoutes);

app.use(notFound);
app.use(handleError);

module.exports = app;
