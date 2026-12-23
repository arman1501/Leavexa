const app = require('./app');
const pool = require('./config/database');
const auth = require('./config/firebase');

const port = process.env.PORT || 3000;

async function start() {
  await pool.query('SELECT 1');
  console.log('MySQL connected');

  await auth.listUsers(1);
  console.log('Firebase connected');

  app.listen(port, () => console.log(`Leavexa API is running on port ${port}`));
}

start().catch((error) => {
  console.error('Could not start:', error.message || error.code);
  process.exit(1);
});
