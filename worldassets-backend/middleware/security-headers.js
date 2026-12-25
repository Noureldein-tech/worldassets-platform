const env = require("../config/env");

function handleSecurityAndCors(req, res) {
  const allowedOrigins = env.ALLOWED_ORIGINS.split(",").map(o => o.trim());
  const origin = req.headers.origin;

  if (origin && allowedOrigins.includes(origin)) {
    res.setHeader("Access-Control-Allow-Origin", origin);
  } else {
    // If not matching, we do not set Access-Control-Allow-Origin, or set it to allowedOrigins[0] in dev
    if (env.NODE_ENV === "development" && allowedOrigins.length > 0) {
      res.setHeader("Access-Control-Allow-Origin", allowedOrigins[0]);
    }
  }

  res.setHeader("Access-Control-Allow-Credentials", "true");
  res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS, PUT, PATCH, DELETE");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, Authorization, Idempotency-Key, X-Request-ID, X-Requested-With, Accept");

  // Helmet Security Headers
  res.setHeader("X-Content-Type-Options", "nosniff");
  res.setHeader("X-Frame-Options", "DENY");
  res.setHeader("X-XSS-Protection", "1; mode=block");
  res.setHeader("Referrer-Policy", "no-referrer");
  res.setHeader("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none';");

  if (req.method === "OPTIONS") {
    res.statusCode = 200;
    res.end();
    return true; // Indicates preflight was handled
  }

  return false;
}

module.exports = { handleSecurityAndCors };
