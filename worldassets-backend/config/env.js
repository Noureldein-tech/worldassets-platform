const { z } = require("zod");

const envSchema = z.object({
  FIREBASE_SERVICE_ACCOUNT_KEY: z.string().min(1, "Firebase service account key is required"),
  RESEND_API_KEY: z.string().min(1, "Resend API key is required"),
  CLOUDINARY_CLOUD_NAME: z.string().min(1, "Cloudinary cloud name is required"),
  CLOUDINARY_API_KEY: z.string().min(1, "Cloudinary API key is required"),
  CLOUDINARY_API_SECRET: z.string().min(1, "Cloudinary API secret is required"),
  ALLOWED_ORIGINS: z.string().min(1, "Allowed origins are required"),
  SENTRY_DSN: z.string().optional(),
  NODE_ENV: z.enum(["development", "production", "test"]).default("production")
});

const parsed = envSchema.safeParse(process.env);

if (!parsed.success) {
  console.error("❌ Invalid environment configuration:", parsed.error.format());
  throw new Error("Invalid environment configuration");
}

module.exports = parsed.data;
