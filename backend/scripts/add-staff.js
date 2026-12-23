const firebaseAuth = require('../src/config/firebase');
const pool = require('../src/config/database');
const staff = require('../database/staff.json');

async function addStaff() {
  for (const person of staff) {
    let account;
    try {
      account = await firebaseAuth.getUserByEmail(person.email);
    } catch (error) {
      if (error.code !== 'auth/user-not-found') throw error;
      console.log(`NOT IN FIREBASE  ${person.email}`);
      continue;
    }

    await pool.query(
      `INSERT IGNORE INTO users
         (firebase_uid, full_name, email, employee_id, role, department_id, designation, approval_status)
       VALUES (?, ?, ?, ?, ?, ?, ?, 'approved')`,
      [
        account.uid,
        person.fullName,
        person.email,
        person.employeeId,
        person.role,
        person.departmentId,
        person.designation,
      ]
    );
    console.log(`OK  ${person.role}  ${person.email}`);
  }
}

addStaff()
  .catch((error) => {
    console.error('Failed:', error.message);
    process.exitCode = 1;
  })
  .finally(() => pool.end());
