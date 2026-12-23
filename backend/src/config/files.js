const fs = require('node:fs/promises');
const path = require('node:path');
const { randomUUID } = require('node:crypto');
const { ApiError } = require('../middleware/errors');

const uploads = path.join(__dirname, '../../uploads');

// The first bytes show the real type, even when the file name is wrong
const types = [
  { start: '25504446', extension: 'pdf', contentType: 'application/pdf' },
  { start: 'ffd8ff', extension: 'jpg', contentType: 'image/jpeg' },
  { start: '89504e47', extension: 'png', contentType: 'image/png' },
];

// Saves a file sent as base64 text. folder is 'photos' or 'documents'
async function saveFile(folder, base64, allowed) {
  const data = Buffer.from(base64, 'base64');
  const type = types.find((item) => data.toString('hex', 0, 4).startsWith(item.start));

  if (!type || !allowed.includes(type.extension)) {
    throw new ApiError(400, `Please choose a ${allowed.join(', ').toUpperCase()} file.`);
  }

  const name = `${folder}/${randomUUID()}.${type.extension}`;
  await fs.mkdir(path.join(uploads, folder), { recursive: true });
  await fs.writeFile(path.join(uploads, name), data);
  return { path: name, contentType: type.contentType, size: data.length };
}

async function deleteFile(name) {
  await fs.rm(path.join(uploads, name), { force: true });
}

module.exports = { uploads, saveFile, deleteFile };
