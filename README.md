# WorldAssets — Smart Fixed Assets & IAS 16 Accounting Platform

Multi-tenant fixed asset tracking, custody governance, and automated **IAS 16 / EAS 10** depreciation platform built with **Flutter Clean Architecture**, **7-Role Firestore RBAC**, **Hive Offline Cache**, and a **Node.js Serverless API**.

> **Note:** Sanitized showcase copy of the original private production system. Architecture and design decisions are public; client code and data remain private.

> Recognized with the **Best Project Award** at the Egyptian E-Learning University (EELU), featured on the official university podcast, with modules adopted into the following academic year's curriculum.
>
> Live interactive case study (RBAC inspector + IAS 16 calculator): **[nourmaher.cv/work/worldassets](https://nourmaher.cv/work/worldassets)**

## Preview

| Web Landing | Mobile Assets UI | Mobile Reports UI |
| :---: | :---: | :---: |
| ![WorldAssets Web Landing](screens/web-landing.png) | ![WorldAssets Assets Screen](screens/mobile-assets.png) | ![WorldAssets Reports Screen](screens/mobile-reports.png) |

## Architecture Overview

- **`lib/` (Flutter + Dart):** Clean Architecture with **BLoC** state management, `GetIt` dependency injection, QR scanning, GPS location tagging, bilingual EN/AR localization, and **Hive** local offline caching for low-connectivity factory/warehouse audits.
- **`lib/features/assets/domain/utils/depreciation_engine.dart`:** Chronological monthly depreciation engine supporting:
  - Capitalization threshold validation (**EAS 10 / IAS 16**)
  - Non-depreciating Land handling
  - **Straight-Line**, **Double Declining Balance (200%)**, and **Units of Production (UOP)** driven by actual usage logs
  - Prospective estimate changes (**EAS 5 / IAS 8**)
  - Impairment write-downs & reversals (**EAS 31 / IAS 36**) capped by a parallel *"but-for"* carrying-value ceiling
- **`firestore.rules`:** Multi-tenant (`orgId`) **7-role RBAC** (`Owner/Admin`, `Asset Manager`, `Accountant`, `Maintenance`, `Technician`, `Auditor`, `Viewer`) blocking self-role escalation and cross-organization access.
- **`worldassets-backend/` (Node.js Serverless API):** OTP verification flow (60s cooldown, 5/hr rate limit, SHA-256 hashed OTP), Zod input validation, Resend email delivery, signed Cloudinary uploads, and Sentry monitoring.
- **`functions/` (Legacy Cloud Functions Reference):** Initial Firebase Cloud Functions v2 implementation for rate-limited OTP and audit-log flows, kept for reference after moving active serverless endpoints to `worldassets-backend/` on Vercel.
- **`landing_page/`:** Bilingual responsive B2B product landing page.
- **`test/`:** Unit tests covering depreciation calculation edge cases and domain logic.

## Engineering Notes & Planned v2 Refactors

Transparency on trade-offs identified during self-review:
- Replace `Math.random()` in `worldassets-backend/services/auth.service.js` with `crypto.randomInt()` for CSPRNG OTP generation.
- Move outbound email dispatch (`sendOtpEmail`) outside the Firestore `runTransaction` block to prevent duplicate emails on transaction retry.
- Firebase web config values in `lib/main.dart` are sanitized to `--dart-define` environment variables (`FIREBASE_API_KEY`, etc.) and `google-services.json` is excluded from this public repository.
- `lib/core/database/secure_hive_helper.dart` fails closed with a `StateError` if platform secure storage cannot be read/written or if a stored key is invalid, rather than falling back to a hardcoded AES key.

## Running Locally

```bash
# Flutter app
flutter pub get
flutter test
flutter run --dart-define=FIREBASE_API_KEY=... --dart-define=FIREBASE_PROJECT_ID=...

# Serverless backend (configure env vars from worldassets-backend/.env.example)
cd worldassets-backend
npm install
```
