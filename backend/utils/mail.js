// backend/utils/mail.js
// Sends mail only when SMTP_* is configured. Otherwise logs (dev machines)
// and never pretends an email was delivered.
let transporterPromise = null;

async function getTransporter() {
  if (!process.env.SMTP_HOST) return null;
  if (!transporterPromise) {
    transporterPromise = import('nodemailer').then(({ default: nodemailer }) =>
      nodemailer.createTransport({
        host: process.env.SMTP_HOST,
        port: Number(process.env.SMTP_PORT || 587),
        secure: process.env.SMTP_SECURE === 'true',
        auth: process.env.SMTP_USER
          ? { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS }
          : undefined,
      }),
    );
  }
  return transporterPromise;
}

export async function sendPasswordResetEmail(email, rawToken) {
  const subject = 'Reset your M2 Shop password';
  const text = [
    'We received a request to reset your M2 Shop password.',
    '',
    `Your password reset code is: ${rawToken}`,
    'It expires in 30 minutes. If you did not request this, ignore this email.',
  ].join('\n');

  const transporter = await getTransporter();
  if (!transporter) {
    if (process.env.NODE_ENV === 'development') {
      console.info(`[mail:dev-only] password reset for ${email}: ${rawToken}`);
    } else {
      console.warn('[mail] SMTP not configured — password reset email NOT sent');
    }
    return false;
  }

  await transporter.sendMail({
    from: process.env.MAIL_FROM || 'M2 Shop <no-reply@m2shop.local>',
    to: email,
    subject,
    text,
  });
  return true;
}
