import dotenv from 'dotenv';

dotenv.config();

export const env = {
  port: Number(process.env.PORT) || 5000,
  nodeEnv: process.env.NODE_ENV || 'development',
  jwtSecret: process.env.JWT_SECRET || 'phum_yeung_dev_secret_change_in_prod',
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
