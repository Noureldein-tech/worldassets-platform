# WorldAssets Backend Service

This is the standalone production-ready serverless backend for **WorldAssets**, built for deployment on [Vercel](https://vercel.com). It handles secure OTP generation, verification, user/organization registration transactions, and signed file uploads to Cloudinary without direct client credentials exposure.

---

## 🛠 Tech Stack
- **Runtime**: Node.js 20.x
- **Framework**: Vercel Serverless Functions (native endpoints)
- **Database/Auth**: Firebase Admin SDK (Cloud Firestore & Firebase Authentication)
- **Email Gateway**: Resend API
- **Object Storage**: Cloudinary (Signed Upload Streams via Busboy)
- **Monitoring**: Sentry Integration

---

## 🚀 Step-by-Step Deployment Instructions

### 1. Firebase Preparation
1. Go to the [Firebase Console](https://console.firebase.google.com/).
2. Select your project and navigate to **Project Settings > Service Accounts**.
3. Click **Generate New Private Key**. This downloads a JSON file containing your service account key.
4. Convert this JSON object into a single-line stringified JSON format to be placed in `FIREBASE_SERVICE_ACCOUNT_KEY`.
5. Under **Authentication > Sign-in method**, make sure:
   - **Email/Password** provider is enabled.
   - **Google Sign-In** provider is enabled.
6. Under **Firestore Database**, create a production instance and apply the rules in the root `firestore.rules` file.

### 2. Resend Setup
1. Sign up on [Resend](https://resend.com).
2. Go to the API Keys section and generate a new key (`RESEND_API_KEY`).
3. Add and verify your custom domain in the **Domains** settings of your Resend dashboard.
4. Add the generated DNS records (SPF, DKIM, MX) in your domain registrar's administration panel to ensure emails don't end up in spam.

### 3. Cloudinary Setup
1. Create a [Cloudinary](https://cloudinary.com) account.
2. Retrieve your **Cloud Name**, **API Key**, and **API Secret** from the main dashboard.
3. In settings, create the following root folders:
   - `profile_photos`
   - `organization_logos`
   - `asset_images`
   - `asset_attachments`

### 4. Deploying to Vercel
1. Install Vercel CLI locally or link your GitHub repository to Vercel:
   ```bash
   npm install -g vercel
   ```
2. Run the deployment command inside the `worldassets-backend` directory:
   ```bash
   vercel login
   vercel link
   ```
3. Set the environment variables in Vercel project dashboard under **Settings > Environment Variables**, matching the variables in `.env.example`:
   - `FIREBASE_SERVICE_ACCOUNT_KEY` (Paste the single-line stringified JSON)
   - `RESEND_API_KEY`
   - `CLOUDINARY_CLOUD_NAME`
   - `CLOUDINARY_API_KEY`
   - `CLOUDINARY_API_SECRET`
   - `ALLOWED_ORIGINS` (Allowed origins comma separated, e.g. `https://your-app-domain.web.app`)
   - `SENTRY_DSN` (Optional)
   - `NODE_ENV` (Set to `production`)
4. Trigger the final deployment:
   ```bash
   vercel --prod
   ```

---

## 🔒 Security Measures
- **No Client Secrets**: API secrets, Firebase certificate keys, and signed upload routines reside exclusively on the server.
- **Signed Streams**: Files are streamed directly using `busboy` to Cloudinary. No disk write buffering is performed on the server.
- **Input Validation**: Zero-trust Zod schemas validate all inputs (headers, body, params, query) at the boundary.
- **Idempotency**: `Idempotency-Key` headers are verified on signup endpoints to protect against network retries.
