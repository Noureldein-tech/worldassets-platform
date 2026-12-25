const { Resend } = require("resend");
const env = require("../config/env");

// Create Resend client
const resend = new Resend(env.RESEND_API_KEY);

async function sendOtpEmail(email, otp) {
  // Determine sender and receiver based on API key state
  const isSandbox = env.RESEND_API_KEY.startsWith("re_test") || email.endsWith("@example.com");
  const sender = isSandbox ? "onboarding@resend.dev" : "WorldAssets <noreply@worldassets.app>";
  const receiver = email;

  const htmlContent = `
  <!DOCTYPE html>
  <html lang="en" dir="ltr">
  <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <style>
          body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f4f7f6; color: #333333; margin: 0; padding: 20px; }
          .card { background-color: #ffffff; border-radius: 16px; max-width: 500px; margin: 40px auto; padding: 32px; box-shadow: 0 4px 12px rgba(0,0,0,0.05); border: 1px solid #e0e0e0; }
          .logo { font-size: 26px; font-weight: bold; color: #00796b; text-align: center; margin-bottom: 24px; letter-spacing: 1px; }
          .code-container { background-color: #f0f4f3; border-radius: 8px; padding: 18px; font-size: 36px; font-weight: bold; text-align: center; letter-spacing: 8px; color: #004d40; margin: 24px 0; border: 1px dashed #00796b; }
          .text { font-size: 16px; line-height: 1.6; text-align: center; color: #555555; }
          .text-ar { direction: rtl; text-align: right; font-family: 'Cairo', Tahoma, sans-serif; border-top: 1px solid #e0e0e0; padding-top: 16px; margin-top: 24px; color: #555555; }
          .footer { font-size: 12px; color: #999999; text-align: center; margin-top: 32px; }
      </style>
  </head>
  <body>
      <div class="card">
          <div class="logo">WorldAssets</div>
          <p class="text">Your secure verification code is below. It is active for 5 minutes.</p>
          <div class="code-container">${otp}</div>
          
          <!-- RTL Arabic Section -->
          <div class="text-ar">
              <p>رمز التحقق الآمن الخاص بك هو أعلاه. الرمز صالح لمدة 5 دقائق فقط للاستخدام.</p>
          </div>
          
          <div class="footer">
              &copy; ${new Date().getFullYear()} WorldAssets. All rights reserved.
          </div>
      </div>
  </body>
  </html>
  `;

  try {
    await resend.emails.send({
      from: sender,
      to: receiver,
      subject: "WorldAssets Verification Code",
      html: htmlContent
    });
  } catch (error) {
    console.error("❌ Failed to send transactional email via Resend API:", error);
    throw error;
  }
}

module.exports = { sendOtpEmail };
