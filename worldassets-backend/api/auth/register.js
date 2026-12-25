const { z } = require("zod");
const { validate } = require("../../utils/validation");
const { completeRegistration } = require("../../services/auth.service");
const { handleSecurityAndCors } = require("../../middleware/security-headers");
const { handleError, AppError } = require("../../middleware/error-handler");

const registerSchema = z.object({
  body: z.object({
    email: z.string().email("Invalid email format").trim().toLowerCase(),
    password: z.string().min(6, "Password must be at least 6 characters long")
  }),
  query: z.object({}),
  params: z.object({})
});

module.exports = async function handler(req, res) {
  const isPreflight = handleSecurityAndCors(req, res);
  if (isPreflight) return;

  if (req.method !== "POST") {
    res.statusCode = 405;
    res.setHeader("Content-Type", "application/json");
    res.end(JSON.stringify({ error: { code: "METHOD_NOT_ALLOWED", message: "Only POST method is allowed." } }));
    return;
  }

  try {
    const idempotencyKey = req.headers["idempotency-key"];
    if (!idempotencyKey || typeof idempotencyKey !== "string" || idempotencyKey.trim().length === 0) {
      throw new AppError(400, "Idempotency-Key header is required.", "IDEMPOTENCY_KEY_REQUIRED");
    }

    validate(registerSchema, req);

    const { email, password } = req.body;
    const result = await completeRegistration(email, password, idempotencyKey.trim());

    res.statusCode = 200;
    res.setHeader("Content-Type", "application/json");
    res.end(JSON.stringify(result));
  } catch (error) {
    handleError(error, req, res);
  }
};
