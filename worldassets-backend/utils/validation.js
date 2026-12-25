const { AppError } = require("../middleware/error-handler");

function validate(schema, req) {
  const data = {
    body: req.body || {},
    query: req.query || {},
    params: req.params || {}
  };

  const parsed = schema.safeParse(data);
  if (!parsed.success) {
    const details = parsed.error.issues.map(issue => `${issue.path.slice(1).join(".")}: ${issue.message}`).join("; ");
    throw new AppError(400, `Validation failed: ${details}`, "VALIDATION_ERROR");
  }

  // Update request with parsed/cleaned values
  req.body = parsed.data.body;
  req.query = parsed.data.query;
  req.params = parsed.data.params;
}

module.exports = { validate };
