const { onCall, HttpsError } = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");
const crypto = require("crypto");

admin.initializeApp();

const db = admin.firestore();

// Helper to hash string using SHA-256
function sha256(input) {
  return crypto.createHash("sha256").update(input).digest("hex");
}

// Helper to add audit logs
async function addAuditLog(action, userId, email, details) {
  try {
    await db.collection("audit_logs").add({
      action: action,
      userId: userId || null,
      email: email || null,
      details: details,
      timestamp: Date.now(),
    });
  } catch (e) {
    logger.error("Audit log writing failed", { error: e.message });
  }
}

/**
 * 1. sendOtp
 * Generates and sends a secure 6-digit OTP, enforcing rate limits and cooldowns.
 */
exports.sendOtp = onCall(async (request) => {
  const { data } = request;
  if (!data || !data.email) {
    throw new HttpsError("invalid-argument", "Email address is required.");
  }

  const email = data.email.trim().toLowerCase();
  const now = Date.now();

  try {
    const rateLimitRef = db.collection("email_rate_limits").doc(email);
    const otpRef = db.collection("email_otps").doc(email);

    // Run rate limit checks in a transaction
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
        throw new HttpsError(
          "resource-exhausted",
          "Please wait 60 seconds before requesting a new code."
        );
      }

      // B. Hourly request check: max 5 requests per hour
      const oneHourAgo = now - 60 * 60 * 1000;
      rateLimit.hourlyRequests = rateLimit.hourlyRequests.filter(
        (ts) => ts > oneHourAgo
      );

      if (rateLimit.hourlyRequests.length >= 5) {
        throw new HttpsError(
          "resource-exhausted",
          "Too many requests. Please try again in an hour."
        );
      }

      // Generate a secure 6-digit OTP
      const otp = Math.floor(100000 + Math.random() * 900000).toString();
      const otpHash = sha256(otp);

      // Write OTP verification record (5-minute expiry)
      transaction.set(otpRef, {
        hash: otpHash,
        expiresAt: now + 5 * 60 * 1000,
        attempts: 0,
        verified: false
      });

      // Update rate limits
      rateLimit.lastRequestAt = now;
      rateLimit.hourlyRequests.push(now);
      transaction.set(rateLimitRef, rateLimit);

      // Trigger Email delivery using the /mail collection
      const mailRef = db.collection("mail").doc();
      transaction.set(mailRef, {
        to: email,
        message: {
          subject: "WorldAssets Verification Code",
          html: `<p>Your secure verification code is <strong>${otp}</strong>.</p><p>This code expires in 5 minutes.</p>`
        }
      });

      logger.info(`OTP generated and mail triggered for ${email}`, { action: "OTP_SENT" });
    });

    await addAuditLog("OTP_SENT", null, email, "Verification OTP triggered and sent successfully");
    return { success: true };
  } catch (e) {
    if (e instanceof HttpsError) throw e;
    logger.error("Error in sendOtp", { error: e.toString() });
    throw new HttpsError("internal", e.message || "Failed to send verification code.");
  }
});

/**
 * 2. verifyOtp
 * Verifies the user-entered 6-digit OTP code against the secure hash in Firestore.
 */
exports.verifyOtp = onCall(async (request) => {
  const { data } = request;
  if (!data || !data.email || !data.otp) {
    throw new HttpsError("invalid-argument", "Email and OTP code are required.");
  }

  const email = data.email.trim().toLowerCase();
  const enteredOtp = data.otp.trim();
  const now = Date.now();

  try {
    const otpRef = db.collection("email_otps").doc(email);
    let result = { success: false };

    await db.runTransaction(async (transaction) => {
      const otpDoc = await transaction.get(otpRef);
      if (!otpDoc.exists) {
        throw new HttpsError(
          "not-found",
          "Invalid verification code. Please request a new code."
        );
      }

      const otpData = otpDoc.data();
      const expiresAt = otpData.expiresAt || 0;
      const attempts = otpData.attempts || 0;
      const hash = otpData.hash;

      // Check Expiry
      if (now > expiresAt) {
        transaction.delete(otpRef);
        throw new HttpsError(
          "failed-precondition",
          "Verification code expired. Please request a new code."
        );
      }

      // Hash comparison
      const enteredHash = sha256(enteredOtp);
      if (enteredHash === hash) {
        transaction.update(otpRef, { verified: true, verifiedAt: now });
        result = { success: true };
        logger.info(`OTP successfully verified for ${email}`, { action: "OTP_VERIFIED" });
      } else {
        const nextAttempts = attempts + 1;
        if (nextAttempts >= 3) {
          transaction.delete(otpRef);
          throw new HttpsError(
            "resource-exhausted",
            "Too many failed attempts. Please request a new code."
          );
        } else {
          transaction.update(otpRef, { attempts: nextAttempts });
          throw new HttpsError(
            "invalid-argument",
            "Invalid verification code. Please try again."
          );
        }
      }
    });

    if (result.success) {
      await addAuditLog("OTP_VERIFIED", null, email, "OTP code verified successfully");
    }
    return result;
  } catch (e) {
    if (e instanceof HttpsError) throw e;
    logger.error("Error in verifyOtp", { error: e.toString() });
    throw new HttpsError("internal", e.message || "Failed to verify OTP.");
  }
});

/**
 * 3. completeRegistration
 * Performs atomic registration: verifies OTP status, creates user in Firebase Auth,
 * resolves organization/workspace defaults or invitations, creates Firestore documents,
 * and returns a login Custom Token.
 */
exports.completeRegistration = onCall(async (request) => {
  const { data } = request;
  if (!data || !data.email || !data.password) {
    throw new HttpsError("invalid-argument", "Email and Password are required.");
  }

  const email = data.email.trim().toLowerCase();
  const password = data.password;
  const now = Date.now();

  try {
    const otpRef = db.collection("email_otps").doc(email);
    const otpDoc = await otpRef.get();

    // 1. Verify that email OTP was verified within last 15 minutes
    if (!otpDoc.exists) {
      throw new HttpsError("failed-precondition", "Email verification required.");
    }
    const otpData = otpDoc.data();
    if (!otpData.verified || !otpData.verifiedAt || (now - otpData.verifiedAt > 15 * 60 * 1000)) {
      throw new HttpsError("failed-precondition", "Verification expired. Please verify your OTP again.");
    }

    // 2. Create the user account in Firebase Authentication
    const userRecord = await admin.auth().createUser({
      email: email,
      password: password,
      emailVerified: true, // Email is verified via OTP
    });
    const uid = userRecord.uid;

    const defaultOrgId = `org_${uid}`;
    const defaultWorkspaceId = `ws_${uid}`;

    // Initialize atomic batch/transaction for document creation
    const batch = db.batch();

    // 3. Delete OTP record so it cannot be reused
    batch.delete(otpRef);

    // 4. Resolve organization invitation
    const inviteQuery = await db
      .collection("invitations")
      .where("email", isEqualTo: email)
      .where("status", isEqualTo: "pending")
      .limit(1)
      .get();

    let orgId = defaultOrgId;
    let role = "Technician";
    let workspaceIds = [defaultWorkspaceId];
    let isInvited = false;

    if (inviteQuery.docs.length > 0) {
      const inviteDoc = inviteQuery.docs[0];
      const inviteData = inviteDoc.data();
      orgId = inviteData.orgId || orgId;
      role = inviteData.role || role;
      if (inviteData.workspaceIds && inviteData.workspaceIds.length > 0) {
        workspaceIds = inviteData.workspaceIds;
      }
      isInvited = true;

      // Mark invitation accepted
      batch.update(inviteDoc.ref, {
        status: "accepted",
        acceptedUserId: uid,
      });
    }

    // 5. If not invited, initialize a brand new empty Organization profile document
    if (!isInvited) {
      const orgRef = db.collection("organizations").doc(orgId);
      batch.set(orgRef, {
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
        currency: "USD",
      });
    }

    // 6. Create the Firestore User profile document
    const userRef = db.collection("users").doc(uid);
    batch.set(userRef, {
      id: uid,
      email: email,
      isEmailVerified: true,
      orgId: orgId,
      role: role,
      workspaceIds: workspaceIds,
      passwordConfigured: true,
      passwordPromptCompleted: true,
      profileComplete: false,
    });

    // Commit batch
    await batch.commit();

    // 7. Generate custom token for auto-login
    const customToken = await admin.auth().createCustomToken(uid);

    logger.info(`Registration completed for ${email} with uid ${uid}`, { action: "REGISTRATION_COMPLETE" });
    await addAuditLog("REGISTRATION_COMPLETE", uid, email, `Registration successful. User created with orgId ${orgId}`);

    if (isInvited) {
      await addAuditLog("INVITATION_ACCEPTED", uid, email, `User accepted invitation to join organization ${orgId}`);
    }

    return { success: true, customToken: customToken };
  } catch (e) {
    if (e instanceof HttpsError) throw e;
    logger.error("Error in completeRegistration", { error: e.toString() });
    
    // Clean up Firebase Auth user if Firestore transaction fails (prevent phantom Auth accounts)
    try {
      if (e.code !== "email-already-in-use" && e.message && e.message.includes("email already exists")) {
        // Auth already had it, don't delete
      } else {
        const existingUser = await admin.auth().getUserByEmail(email);
        if (existingUser) {
          await admin.auth().deleteUser(existingUser.uid);
          logger.warn(`Cleaned up Auth account for ${email} due to registration batch write failure`);
        }
      }
    } catch (_) {}

    throw new HttpsError("internal", e.message || "Failed to complete registration transaction.");
  }
});

/**
 * 4. createPasswordForGoogleUser
 * Attaches a password credentials login capability to an authenticated Google user.
 */
exports.createPasswordForGoogleUser = onCall(async (request) => {
  const { auth, data } = request;
  if (!auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  if (!data || !data.password) {
    throw new HttpsError("invalid-argument", "Password is required.");
  }

  const uid = auth.uid;
  const password = data.password;

  try {
    const userRecord = await admin.auth().getUser(uid);
    const email = userRecord.email;

    if (!email) {
      throw new HttpsError("failed-precondition", "User must have a verified email address attached.");
    }

    // 1. Update Firebase Auth with the password
    await admin.auth().updateUser(uid, {
      password: password,
    });

    // 2. Update Firestore user document flags
    const userRef = db.collection("users").doc(uid);
    await userRef.update({
      passwordConfigured: true,
      passwordPromptCompleted: true,
    });

    logger.info(`Password successfully linked/configured for Google user ${uid}`, { action: "PASSWORD_LINKED" });
    await addAuditLog("PASSWORD_LINKED", uid, email, "Direct password sign-in configured for social account");

    return { success: true };
  } catch (e) {
    if (e instanceof HttpsError) throw e;
    logger.error("Error in createPasswordForGoogleUser", { error: e.toString() });
    throw new HttpsError("internal", e.message || "Failed to link password credential.");
  }
});
