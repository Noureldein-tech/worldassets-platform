const { z } = require("zod");
const { validate } = require("../../utils/validation");
const { verifyAuth } = require("../../middleware/auth.middleware");
const { createPasswordForGoogleUser } = require("../../services/auth.service");
const { handleSecurityAndCors } = require("../../middleware/security-headers");
const { handleError } = require("../../middleware/error-handler");

const createPasswordSchema = z.object({
  body: z.object({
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
    // 1. Verify Authentication token
    await verifyAuth(req);

    // 2. Validate request body
    validate(createPasswordSchema, req);

    const { password } = req.body;
    const uid = req.user.uid;

    const result = await createPasswordForGoogleUser(uid, password);

    res.statusCode = 200;
    res.setHeader("Content-Type", "application/json");
    res.end(JSON.stringify(result));
  } catch (error) {
    handleError(error, req, res);
  }
};
