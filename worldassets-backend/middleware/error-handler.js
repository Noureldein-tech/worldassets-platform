const Sentry = require("../config/sentry");
const logger = require("../utils/logger");

class AppError extends Error {
  constructor(statusCode, message, errorCode) {
    super(message);
    this.statusCode = statusCode;
    this.errorCode = errorCode;
  }
}

function handleError(error, req, res) {
  const requestId = req.headers["x-request-id"] || "unknown";
  
  // Log locally
  logger.error(error.message || "Unhandled server exception", {
    requestId,
    name: error.name,
    stack: error.stack
  });

  // Capture in Sentry
  if (process.env.SENTRY_DSN) {
    Sentry.captureException(error, {
      extra: {
        requestId,
        url: req.url,
        method: req.method
      }
    });
  }

  // Handle custom app errors
  if (error instanceof AppError) {
    res.statusCode = error.statusCode;
    res.setHeader("Content-Type", "application/json");
    res.end(JSON.stringify({
      error: {
        code: error.errorCode,
        message: error.message
      }
    }));
    return;
  }

  // Mask database or code level exceptions
  res.statusCode = 500;
  res.setHeader("Content-Type", "application/json");
  res.end(JSON.stringify({
    error: {
      code: "INTERNAL_SERVER_ERROR",
      message: "An unexpected error occurred. Please try again later."
    }
  }));
}

module.exports = { AppError, handleError };
