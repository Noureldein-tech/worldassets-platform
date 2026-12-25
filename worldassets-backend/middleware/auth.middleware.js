const { auth } = require("../config/firebase");
const { AppError } = require("./error-handler");

async function verifyAuth(req) {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    throw new AppError(401, "Authentication required.", "UNAUTHENTICATED");
  }

  const idToken = authHeader.split("Bearer ")[1];
  try {
    const decodedToken = await auth.verifyIdToken(idToken);
    req.user = decodedToken;
  } catch (error) {
    throw new AppError(401, "Invalid or expired authentication token.", "UNAUTHENTICATED");
  }
}

module.exports = { verifyAuth };
