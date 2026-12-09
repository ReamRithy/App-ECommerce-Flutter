import dotenv from 'dotenv';

dotenv.config();

const DEFAULT_DEV_JWT_SECRET = 'phum_yeung_dev_secret_change_in_prod';
const nodeEnv = process.env.NODE_ENV || 'development';
const jwtSecret = String(process.env.JWT_SECRET || '').trim() || DEFAULT_DEV_JWT_SECRET;

if (nodeEnv === 'production' && jwtSecret === DEFAULT_DEV_JWT_SECRET) {
  throw new Error('FATAL: JWT_SECRET must be set to a strong secret in production.');
}

const allowedOrigins = String(process.env.ALLOWED_ORIGINS || '')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);

export const env = {
  port: Number(process.env.PORT) || 5000,
  nodeEnv,
  jwtSecret,
  allowedOrigins,
  firebaseServiceAccountJson: process.env.FIREBASE_SERVICE_ACCOUNT_JSON || '',
  firebaseServiceAccountPath:
    process.env.FIREBASE_SERVICE_ACCOUNT_PATH || './serviceAccountKey.json',
  bakongAccountId: process.env.BAKONG_ACCOUNT_ID || 'phum_yeung@aclb',
  bakongMerchantName:
    process.env.BAKONG_MERCHANT_NAME || 'Phum Yeung Restaurant',
  bakongMerchantCity: process.env.BAKONG_MERCHANT_CITY || 'Phnom Penh',
  bakongToken: process.env.BAKONG_TOKEN || '',
  smtpUser: process.env.SMTP_USER || '',
  smtpPass: process.env.SMTP_PASS || '',
};
