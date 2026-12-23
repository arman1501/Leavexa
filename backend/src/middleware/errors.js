const { ZodError } = require('zod');

// Thrown by our own checks, so the user sees the real reason
class ApiError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

function notFound(req, res) {
  res.status(404).json({ error: 'This address does not exist.' });
}

function handleError(error, req, res, next) {
  if (error instanceof ApiError) {
    return res.status(error.status).json({ error: error.message });
  }
  if (error instanceof ZodError) {
    return res.status(400).json({ error: error.issues[0].message });
  }
  if (error.type === 'entity.too.large') {
    return res.status(413).json({ error: 'The file is too large. The limit is 10 MB.' });
  }
  // Express found a mistake in the request itself, such as broken JSON
  if (error.status >= 400 && error.status < 500) {
    return res.status(error.status).json({ error: 'The request is not valid.' });
  }

  console.error(error);
  res.status(500).json({ error: 'Something went wrong. Please try again.' });
}

module.exports = { ApiError, notFound, handleError };
