const { z } = require("zod");
const { validate } = require("../../utils/validation");
const { sendOtp } = require("../../services/auth.service");
const { handleSecurityAndCors } = require("../../middleware/security-headers");
const { handleError } = require("../../middleware/error-handler");

const sendOtpSchema = z.object({
  body: z.object({
    email: z.string().email("Invalid email format").trim().toLowerCase()
  }),
  query: z.object({}),
  params: z.object({})
});

module.exports = async function handler(req, res) {
  // Handle preflight and standard headers
  const isPreflight = handleSecurityAndCors(req, res);
  if (isPreflight) return;

  if (req.method !== "POST") {
    res.statusCode = 405;
    res.setHeader("Content-Type", "application/json");
    res.end(JSON.stringify({ error: { code: "METHOD_NOT_ALLOWED", message: "Only POST method is allowed." } }));
    return;
  }

  try {
    // Validate request schema
    validate(sendOtpSchema, req);

    const { email } = req.body;
    await sendOtp(email);

    res.statusCode = 200;
    res.setHeader("Content-Type", "application/json");
    res.end(JSON.stringify({ success: true }));
  } catch (error) {
    handleError(error, req, res);
  }
};
