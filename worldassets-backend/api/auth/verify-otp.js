const { z } = require("zod");
const { validate } = require("../../utils/validation");
const { verifyOtp } = require("../../services/auth.service");
const { handleSecurityAndCors } = require("../../middleware/security-headers");
const { handleError } = require("../../middleware/error-handler");

const verifyOtpSchema = z.object({
  body: z.object({
    email: z.string().email("Invalid email format").trim().toLowerCase(),
    otp: z.string().min(1, "Verification OTP code is required").trim()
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
    validate(verifyOtpSchema, req);

    const { email, otp } = req.body;
    await verifyOtp(email, otp);

    res.statusCode = 200;
    res.setHeader("Content-Type", "application/json");
    res.end(JSON.stringify({ success: true }));
  } catch (error) {
    handleError(error, req, res);
  }
};
