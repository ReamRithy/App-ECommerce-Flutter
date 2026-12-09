import nodemailer from 'nodemailer';
import { env } from '../config/env.js';

let transporter = null;

function getTransporter() {
  if (transporter) return transporter;
  const user = String(env.smtpUser || '').trim();
  const pass = String(env.smtpPass || '').replace(/\s+/g, '');
  if (!user || !pass) return null;

  transporter = nodemailer.createTransport({
    service: 'gmail',
    auth: {
      user,
      pass,
    },
  });
  return transporter;
}

/**
 * Sends a 6-digit verification OTP email via Gmail SMTP when configured.
 * Returns false if SMTP is unconfigured or fails so callers can fall back cleanly.
 */
export async function sendOtpEmail({ to, name, code }) {
  const mailTransporter = getTransporter();
  if (!mailTransporter) return false;

  const sender = String(env.smtpUser || '').trim();
  const safeName = String(name || 'អតិថិជន')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;');
  const cleanCode = String(code || '').trim();

  try {
    await mailTransporter.sendMail({
      from: `"Phum Yeung Restaurant" <${sender}>`,
      to,
      subject: 'លេខកូដផ្ទៀងផ្ទាត់គណនី - ភោជនីយដ្ឋាន ភូមិយើង',
      text: `សួស្តី ${name || 'អតិថិជន'},\n\nលេខកូដផ្ទៀងផ្ទាត់ ៦ ខ្ទង់របស់អ្នកគឺ៖ ${cleanCode}\nលេខកូដនេះមានសុពលភាព ១០ នាទី។`,
      html: `
        <div style="background-color: #F6F7FB; padding: 28px 16px; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif;">
          <div style="max-width: 460px; margin: 0 auto; background-color: #FFFFFF; border: 1px solid #ECEEF2; border-radius: 20px; overflow: hidden;">
            <div style="background: linear-gradient(135deg, #F95620, #D93B0C); padding: 20px 24px; text-align: center;">
              <div style="color: #FFFFFF; font-size: 20px; font-weight: 800; margin: 0;">ភោជនីយដ្ឋាន ភូមិយើង</div>
              <div style="color: rgba(255,255,255,0.88); font-size: 12px; margin-top: 4px;">Phum Yeung Restaurant</div>
            </div>
            <div style="padding: 24px;">
              <p style="margin: 0 0 8px 0; font-size: 15px; color: #1A1D26;">សួស្តី <strong>${safeName}</strong>,</p>
              <p style="margin: 0 0 18px 0; font-size: 13.5px; line-height: 1.6; color: #525866;">សូមចម្លង ឬបញ្ចូលលេខកូដផ្ទៀងផ្ទាត់ ៦ ខ្ទង់ខាងក្រោម ដើម្បីបញ្ជាក់គណនីរបស់អ្នក៖</p>
              <div style="background-color: #FFF7F3; border: 1.5px solid #FED7AA; border-radius: 14px; padding: 18px 16px; text-align: center; margin: 0 0 18px 0;">
                <span style="display: inline-block; font-family: 'Courier New', Courier, monospace; font-size: 32px; font-weight: 800; letter-spacing: 8px; color: #F95620;">${cleanCode}</span>
              </div>
              <div style="border-top: 1px solid #ECEEF2; padding-top: 14px; font-size: 12px; line-height: 1.6; color: #8E95A2;">
                លេខកូដនេះមានសុពលភាពរយៈពេល <strong>១០ នាទី</strong>។ សូមកុំចែករំលែកលេខកូដនេះជាមួយអ្នកដទៃឡើយ។
              </div>
            </div>
          </div>
        </div>
      `,
    });
    return true;
  } catch (err) {
    console.warn('OTP email send failed, falling back to devCode:', err.message);
    return false;
  }
}
