const readline = require('node:readline/promises');
const firebaseAuth = require('../src/config/firebase');

// For the day the Admin is locked out: run this on the server computer
async function resetPassword() {
  const input = readline.createInterface({ input: process.stdin, output: process.stdout });
  const email = (await input.question('Email: ')).trim();
  const password = await input.question('New password (at least 8 characters): ');
  input.close();

  if (password.length < 8) throw new Error('The password is too short.');

  const { uid } = await firebaseAuth.getUserByEmail(email);
  await firebaseAuth.updateUser(uid, { password });
  await firebaseAuth.revokeRefreshTokens(uid);
  console.log(`New password saved for ${email}`);
}

resetPassword().catch((error) => {
  console.error('Failed:', error.message);
  process.exitCode = 1;
});
