const pool = require('../src/config/database');

async function checkDatabase() {
  try {
    const [[info]] = await pool.query('SELECT DATABASE() AS name, VERSION() AS version');
    console.log(`Connected to MySQL ${info.version}, database "${info.name}"`);

    const [tables] = await pool.query(
      'SELECT table_name AS name FROM information_schema.tables WHERE table_schema = DATABASE()'
    );

    for (const table of tables) {
      const [[row]] = await pool.query('SELECT COUNT(*) AS total FROM ??', [table.name]);
      console.log(`${table.name}: ${row.total} rows`);
    }
  } catch (error) {
    console.error('Could not connect:', error.message || error.code);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
}

checkDatabase();
