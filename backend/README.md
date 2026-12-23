# Leavexa backend

REST API for the Leavexa app. Node.js, Express and MySQL. Firebase Admin checks the logins and sends the notifications.

## Set up

Needs Node.js 22 or newer and MySQL 8 or newer.

```bash
npm install
mysql -u root -p < database/schema.sql
mysql -u root -p < database/seed.sql
cp .env.example .env
```

1. Write your MySQL password in `.env`.
2. Save the Firebase service account key here as `serviceAccountKey.json`.
3. Never share these two files or add them to Git.

```bash
npm run db:check
npm run staff:add
npm start
```

An older database needs the files of `database/migrations` once, in the order of their numbers. Take a backup first.

## Commands

| Command | Use |
| --- | --- |
| `npm start` | Starts the API |
| `npm run dev` | Starts it and restarts after each change |
| `npm run db:check` | Shows the MySQL version and the tables |
| `npm run staff:add` | Adds the staff accounts of Firebase to MySQL |
| `npm run password:reset` | Sets a new password when the Admin is locked out |
| `npm test` | Runs the tests |

## Folders

| Folder | Content |
| --- | --- |
| `src/routes` | Addresses and the roles that may use them |
| `src/controllers` | Checks the input and does the work |
| `src/models` | MySQL queries and the leave balance |
| `src/middleware` | Login, roles and errors |
| `src/config` | MySQL, Firebase, files and transactions |
| `database` | Tables, first data and changes |
| `uploads` | Photos and leave documents (made by the API) |

## Test

The tests use their own database, `leavexa_test`, and the Firebase Auth emulator on port 9099. They never touch the real data.

```bash
sed 's/leavexa/leavexa_test/g' database/schema.sql | mysql -u root -p
sed 's/leavexa/leavexa_test/g' database/seed.sql | mysql -u root -p
echo '{"emulators":{"auth":{"port":9099}}}' > firebase.json
npx firebase-tools emulators:start --only auth --project demo-leavexa
```

Run `npm test` in a second terminal.
