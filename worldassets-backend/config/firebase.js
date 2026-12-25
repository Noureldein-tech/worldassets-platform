const admin = require("firebase-admin");
const env = require("./env");

if (admin.apps.length === 0) {
  try {
    const serviceAccount = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_KEY);
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount)
    });
  } catch (error) {
    console.error("❌ Failed to parse FIREBASE_SERVICE_ACCOUNT_KEY or initialize Firebase Admin SDK:", error);
    throw error;
  }
}

const db = admin.firestore();
const auth = admin.auth();

module.exports = { admin, db, auth };
