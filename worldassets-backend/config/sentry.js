const Sentry = require("@sentry/node");
const env = require("./env");

if (env.SENTRY_DSN) {
  Sentry.init({
    dsn: env.SENTRY_DSN,
    environment: env.NODE_ENV,
    tracesSampleRate: env.NODE_ENV === "production" ? 0.1 : 1.0,
  });
  console.log("✈️ Sentry initialized successfully.");
} else {
  console.log("ℹ️ Sentry DSN not provided. Sentry logging disabled.");
}

module.exports = Sentry;
