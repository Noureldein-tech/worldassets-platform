const crypto = require("crypto");
const { db, auth, admin } = require("../config/firebase");
const { sendOtpEmail } = require("./resend.service");
const { AppError } = require("../middleware/error-handler");
const logger = require("../utils/logger");

// Helper to hash using SHA-256
function sha256(input) {
  return crypto.createHash("sha256").update(input).digest("hex");
}

// Helper to add audit logs
async function addAuditLog(action, userId, email, details) {
  try {
    await db.collection("audit_logs").add({
      action,
      userId: userId || null,
      email: email || null,
      details,
      timestamp: Date.now()
    });
  } catch (e) {
    logger.error("Audit log writing failed", { error: e.message });
  }
}

/**
 * Generates and sends a secure 6-digit OTP, enforcing rate limits and cooldowns.
 */
async function sendOtp(email) {
  const cleanEmail = email.trim().toLowerCase();
  const now = Date.now();

  const rateLimitRef = db.collection("email_rate_limits").doc(cleanEmail);
  const otpRef = db.collection("email_otps").doc(cleanEmail);

  let generatedOtp = "";

  await db.runTransaction(async (transaction) => {
    const rateLimitDoc = await transaction.get(rateLimitRef);
    let rateLimit = {
      lastRequestAt: 0,
      hourlyRequests: []
    };

    if (rateLimitDoc.exists) {
      const docData = rateLimitDoc.data();
      rateLimit.lastRequestAt = docData.lastRequestAt || 0;
      rateLimit.hourlyRequests = docData.hourlyRequests || [];
    }

    // A. Cooldown check: 60 seconds
    if (now - rateLimit.lastRequestAt < 60 * 1000) {
      throw new AppError(429, "Please wait 60 seconds before requesting a new code.", "RATE_LIMIT_COOLDOWN");
    }

    // B. Hourly check: max 5 requests per hour
    const oneHourAgo = now - 60 * 60 * 1000;
    rateLimit.hourlyRequests = rateLimit.hourlyRequests.filter(ts => ts > oneHourAgo);

    if (rateLimit.hourlyRequests.length >= 5) {
      throw new AppError(429, "Too many requests. Please try again in an hour.", "RATE_LIMIT_HOURLY");
    }

    // Generate secure 6-digit OTP
    const otp = Math.floor(100000 + Math.random() * 900000).toString();
    generatedOtp = otp;
    const otpHash = sha256(otp);

    // Save hashed OTP verification (5 minutes expiry)
    transaction.set(otpRef, {
      hash: otpHash,
      expiresAt: now + 5 * 60 * 1000,
      attempts: 0,
      verified: false
    });

    // Update rate limit doc
    rateLimit.lastRequestAt = now;
    rateLimit.hourlyRequests.push(now);
    transaction.set(rateLimitRef, rateLimit);

    // Trigger email via Resend Service
    try {
      await sendOtpEmail(cleanEmail, otp);
      logger.info(`OTP generated and sent to ${cleanEmail}`);
    } catch (emailError) {
      logger.error(`Failed to send email to ${cleanEmail}`, { error: emailError.message });
    }
  });

  await addAuditLog("OTP_SENT", null, cleanEmail, "Verification OTP generated");
  return generatedOtp;
}

/**
 * Verifies the user-entered 6-digit OTP code against the secure hash in Firestore.
 */
async function verifyOtp(email, enteredOtp) {
  const cleanEmail = email.trim().toLowerCase();
  const now = Date.now();
  const otpRef = db.collection("email_otps").doc(cleanEmail);

  let isVerified = false;

  await db.runTransaction(async (transaction) => {
    const otpDoc = await transaction.get(otpRef);
    if (!otpDoc.exists) {
      throw new AppError(404, "Invalid verification code. Please request a new code.", "OTP_NOT_FOUND");
    }

    const otpData = otpDoc.data();
    const expiresAt = otpData.expiresAt || 0;
    const attempts = otpData.attempts || 0;
    const hash = otpData.hash;

    // Check expiry
    if (now > expiresAt) {
      transaction.delete(otpRef);
      throw new AppError(400, "Verification code expired. Please request a new code.", "OTP_EXPIRED");
    }

    // Hash comparison
    const enteredHash = sha256(enteredOtp);
    if (enteredHash === hash) {
      transaction.update(otpRef, { verified: true, verifiedAt: now });
      isVerified = true;
      logger.info(`OTP successfully verified for ${cleanEmail}`);
    } else {
      const nextAttempts = attempts + 1;
      if (nextAttempts >= 3) {
        transaction.delete(otpRef);
        throw new AppError(429, "Too many failed attempts. Please request a new code.", "OTP_MAX_ATTEMPTS");
      } else {
        transaction.update(otpRef, { attempts: nextAttempts });
        throw new AppError(400, "Invalid verification code. Please try again.", "OTP_INVALID");
      }
    }
  });

  if (isVerified) {
    await addAuditLog("OTP_VERIFIED", null, cleanEmail, "OTP code verified successfully");
  }
}

/**
 * Performs atomic and idempotent registration: verifies OTP status, creates user in Firebase Auth,
 * resolves organization/workspace defaults or invitations, creates Firestore documents,
 * and returns a login Custom Token.
 */
async function completeRegistration(email, password, idempotencyKey) {
  const cleanEmail = email.trim().toLowerCase();
  const now = Date.now();

  const idempotencyRef = db.collection("idempotency_keys").doc(idempotencyKey);

  // 1. Idempotency Check
  const keyDoc = await idempotencyRef.get();
  if (keyDoc.exists) {
    const keyData = keyDoc.data();
    if (keyData.status === "completed") {
      logger.info(`Idempotency hit for key ${idempotencyKey}. Returning cached token.`);
      return { success: true, customToken: keyData.customToken };
    }
    if (keyData.status === "processing") {
      throw new AppError(409, "Registration is already in progress for this request.", "DUPLICATE_REQUEST");
    }
  }

  // Set idempotency state to processing
  await idempotencyRef.set({ status: "processing", createdAt: now });

  let uid = null;
  let isNewUserCreated = false;

  try {
    const otpRef = db.collection("email_otps").doc(cleanEmail);
    const otpDoc = await otpRef.get();

    // Verify OTP was verified within last 15 minutes
    if (!otpDoc.exists) {
      throw new AppError(400, "Email verification required.", "OTP_REQUIRED");
    }
    const otpData = otpDoc.data();
    if (!otpData.verified || !otpData.verifiedAt || (now - otpData.verifiedAt > 15 * 60 * 1000)) {
      throw new AppError(400, "Verification expired. Please verify your OTP again.", "OTP_EXPIRED_SIGNUP");
    }

    // Check if user already exists in Auth (idempotency check)
    let userRecord;
    try {
      userRecord = await auth.getUserByEmail(cleanEmail);
      uid = userRecord.uid;
      if (!userRecord.emailVerified) {
        await auth.updateUser(uid, { emailVerified: true });
        logger.info(`Updated existing user emailVerified to true for ${cleanEmail}`);
      }
    } catch (authError) {
      if (authError.code === "auth/user-not-found") {
        // Create brand new user account
        userRecord = await auth.createUser({
          email: cleanEmail,
          password: password,
          emailVerified: true
        });
        uid = userRecord.uid;
        isNewUserCreated = true;
      } else {
        throw authError;
      }
    }

    const defaultOrgId = `org_${uid}`;
    const defaultWorkspaceId = `ws_${uid}`;

    // Execute atomic document creation via transaction
    await db.runTransaction(async (transaction) => {
      // Clean up verification record
      transaction.delete(otpRef);

      // Check for pending invitation
      const inviteQuery = await db.collection("invitations")
        .where("email", "==", cleanEmail)
        .where("status", "==", "pending")
        .limit(1)
        .get();

      let orgId = defaultOrgId;
      let role = "Technician";
      let workspaceIds = [defaultWorkspaceId];
      let isInvited = false;
      let inviteDocRef = null;

      if (inviteQuery.docs.length > 0) {
        const inviteDoc = inviteQuery.docs[0];
        const inviteData = inviteDoc.data();
        orgId = inviteData.orgId || orgId;
        role = inviteData.role || role;
        if (inviteData.workspaceIds && inviteData.workspaceIds.length > 0) {
          workspaceIds = inviteData.workspaceIds;
        }
        isInvited = true;
        inviteDocRef = inviteDoc.ref;

        transaction.update(inviteDocRef, {
          status: "accepted",
          acceptedUserId: uid
        });
      }

      // If not invited, initialize organization document
      if (!isInvited) {
        const orgRef = db.collection("organizations").doc(orgId);
        transaction.set(orgRef, {
          id: orgId,
          name: "",
          industry: "",
          location: "",
          email: "",
          phone: "",
          logoUrl: "",
          valuation: 0.0,
          employeeCount: 1,
          capitalizationThreshold: 5000.0,
          currency: "USD"
        });
      }

      // Create main User document in Firestore
      const userRef = db.collection("users").doc(uid);
      transaction.set(userRef, {
        id: uid,
        email: cleanEmail,
        isEmailVerified: true,
        orgId,
        role,
        workspaceIds,
        passwordConfigured: true,
        passwordPromptCompleted: true,
        profileComplete: false
      });
    });

    // Generate Custom Login Token
    const customToken = await auth.createCustomToken(uid);

    // Save final response in idempotency keys
    await idempotencyRef.update({
      status: "completed",
      customToken,
      completedAt: Date.now()
    });

    logger.info(`Registration completed atomically for ${cleanEmail} (uid: ${uid})`);
    await addAuditLog("REGISTRATION_COMPLETE", uid, cleanEmail, `Registration successful. User created with orgId org_${uid}`);

    if (isNewUserCreated) {
      await addAuditLog("USER_CREATED", uid, cleanEmail, `Auth record created for email ${cleanEmail}`);
    }

    return { success: true, customToken };
  } catch (error) {
    logger.error("❌ Registration transaction failed", { error: error.message });

    // Mark idempotency key failed to allow retries
    await idempotencyRef.update({ status: "failed", error: error.message }).catch(() => { });

    // Rollback Firebase Auth User creation if we created a phantom record
    if (isNewUserCreated && uid) {
      try {
        await auth.deleteUser(uid);
        logger.warn(`Rollback Auth: Deleted phantom account for ${cleanEmail}`);
      } catch (cleanupError) {
        logger.error("❌ Cleanup failed to delete auth account", { uid, error: cleanupError.message });
      }
    }

    throw error;
  }
}

/**
 * Attaches a password credentials login capability to an authenticated Google user.
 */
async function createPasswordForGoogleUser(uid, password) {
  try {
    const userRecord = await auth.getUser(uid);
    const email = userRecord.email;

    if (!email) {
      throw new AppError(400, "User must have a verified email address attached.", "EMAIL_REQUIRED");
    }

    // 1. Update Firebase Auth with the password
    await auth.updateUser(uid, { password });

    // 2. Update Firestore user document flags
    const userRef = db.collection("users").doc(uid);
    await userRef.update({
      passwordConfigured: true,
      passwordPromptCompleted: true
    });

    logger.info(`Password successfully linked/configured for Google user ${uid}`);
    await addAuditLog("PASSWORD_LINKED", uid, email, "Direct password sign-in configured for social account");

    return { success: true };
  } catch (error) {
    logger.error("❌ Google password linking failed", { uid, error: error.message });
    throw error;
  }
}

module.exports = {
  sendOtp,
  verifyOtp,
  completeRegistration,
  createPasswordForGoogleUser
};
