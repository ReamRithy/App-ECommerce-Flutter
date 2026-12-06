import crypto from 'node:crypto';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { sendOtpEmail } from '../utils/mailer.js';

const OTP_TTL_MS = 10 * 60 * 1000;

function generateOtp() {
  return String(crypto.randomInt(100000, 1000000));
}

function signToken(customer) {
  return jwt.sign(
    {
      id: customer.id,
      email: customer.email,
      role: customer.role || 'customer',
    },
    env.jwtSecret,
    { expiresIn: '30d' },
  );
}

function sanitizeCustomer(id, data, token = '') {
  return {
    id,
    name: data.name || 'អតិថិជន',
    email: data.email || '',
    phone: data.phone || '',
    address: data.address || '',
    avatar: data.avatar || '',
    role: data.role || 'customer',
    ...(token ? { token } : {}),
  };
}

export async function registerCustomer(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const {
      name = '',
      email = '',
      password = '',
      phone = '',
      address = '',
    } = req.body || {};

    const cleanName = String(name).trim();
    const cleanEmail = String(email).trim().toLowerCase();
    const cleanPassword = String(password).trim();

    if (cleanName.length < 2 || !cleanEmail.includes('@') || cleanPassword.length < 6) {
      return res.status(400).json({
        success: false,
        message: 'សូមបំពេញឈ្មោះ អ៊ីមែល និងពាក្យសម្ងាត់ (យ៉ាងតិច ៦ តួអក្សរ) ឱ្យបានត្រឹមត្រូវ',
      });
    }

    const existingSnap = await db
      .collection('customers')
      .where('email', '==', cleanEmail)
      .limit(1)
      .get();

    if (!existingSnap.empty) {
      const existingDoc = existingSnap.docs[0];
      if (existingDoc.data().isVerified) {
        return res.status(409).json({
          success: false,
          message: 'អ៊ីមែលនេះត្រូវបានចុះឈ្មោះរួចហើយ',
        });
      }
    }

    const passwordHash = await bcrypt.hash(cleanPassword, 10);
    const otpCode = generateOtp();
    const now = new Date().toISOString();
    const payload = {
      name: cleanName,
      email: cleanEmail,
      passwordHash,
      phone: String(phone).trim(),
      address: String(address).trim(),
      role: 'customer',
      isVerified: false,
      otpCode,
      otpExpiresAt: Date.now() + OTP_TTL_MS,
      updatedAt: now,
    };

    if (!existingSnap.empty) {
      await existingSnap.docs[0].ref.update(payload);
    } else {
      await db.collection('customers').add({
        ...payload,
        createdAt: now,
      });
    }

    const emailSent = await sendOtpEmail({
      to: cleanEmail,
      name: cleanName,
      code: otpCode,
    });

    return res.status(201).json({
      success: true,
      emailSent,
      ...(!emailSent ? { devCode: otpCode } : {}),
      message: 'លេខកូដសម្ងាត់ ៦ ខ្ទង់ត្រូវបានផ្ញើទៅកាន់អ៊ីមែលរបស់អ្នក',
    });
  } catch (err) {
    return next(err);
  }
}

export async function verifyCustomerOtp(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const cleanEmail = String(req.body?.email || '').trim().toLowerCase();
    const cleanCode = String(req.body?.code || '').trim();

    if (!cleanEmail || !cleanCode) {
      return res.status(400).json({
        success: false,
        message: 'សូមបញ្ចូលអ៊ីមែល និងលេខកូដផ្ទៀងផ្ទាត់',
      });
    }

    const snap = await db
      .collection('customers')
      .where('email', '==', cleanEmail)
      .limit(1)
      .get();

    if (snap.empty) {
      return res.status(404).json({
        success: false,
        message: 'រកមិនឃើញគណនីនេះទេ',
      });
    }

    const doc = snap.docs[0];
    const customer = doc.data();

    if (customer.otpCode !== cleanCode || Date.now() > Number(customer.otpExpiresAt || 0)) {
      return res.status(400).json({
        success: false,
        message: 'លេខកូដសម្ងាត់មិនត្រឹមត្រូវ ឬផុតកំណត់ហើយ',
      });
    }

    await doc.ref.update({
      isVerified: true,
      otpCode: null,
      otpExpiresAt: null,
      updatedAt: new Date().toISOString(),
    });

    const token = signToken({ id: doc.id, ...customer });
    return res.status(200).json({
      success: true,
      data: sanitizeCustomer(doc.id, customer, token),
    });
  } catch (err) {
    return next(err);
  }
}

export async function resendCustomerOtp(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const cleanEmail = String(req.body?.email || '').trim().toLowerCase();
    if (!cleanEmail) {
      return res.status(400).json({
        success: false,
        message: 'សូមបញ្ចូលអ៊ីមែល',
      });
    }

    const snap = await db
      .collection('customers')
      .where('email', '==', cleanEmail)
      .limit(1)
      .get();

    if (snap.empty) {
      return res.status(404).json({
        success: false,
        message: 'រកមិនឃើញគណនីនេះទេ',
      });
    }

    const doc = snap.docs[0];
    const customer = doc.data();
    const otpCode = generateOtp();

    await doc.ref.update({
      otpCode,
      otpExpiresAt: Date.now() + OTP_TTL_MS,
      updatedAt: new Date().toISOString(),
    });

    const emailSent = await sendOtpEmail({
      to: cleanEmail,
      name: customer.name,
      code: otpCode,
    });

    return res.status(200).json({
      success: true,
      emailSent,
      ...(!emailSent ? { devCode: otpCode } : {}),
      message: 'លេខកូដថ្មីត្រូវបានផ្ញើទៅកាន់អ៊ីមែលរបស់អ្នក',
    });
  } catch (err) {
    return next(err);
  }
}

export async function loginCustomer(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const cleanEmail = String(req.body?.email || '').trim().toLowerCase();
    const cleanPassword = String(req.body?.password || '').trim();

    if (!cleanEmail || !cleanPassword) {
      return res.status(400).json({
        success: false,
        message: 'សូមបញ្ចូលអ៊ីមែល និងពាក្យសម្ងាត់',
      });
    }

    const snap = await db
      .collection('customers')
      .where('email', '==', cleanEmail)
      .limit(1)
      .get();

    if (snap.empty) {
      return res.status(401).json({
        success: false,
        message: 'អុីមែល ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវ',
      });
    }

    const doc = snap.docs[0];
    const customer = doc.data();
    const isMatch = await bcrypt.compare(cleanPassword, customer.passwordHash || '');

    if (!isMatch) {
      return res.status(401).json({
        success: false,
        message: 'អុីមែល ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវ',
      });
    }

    if (!customer.isVerified) {
      const otpCode =
        customer.otpCode && Date.now() < Number(customer.otpExpiresAt || 0)
          ? customer.otpCode
          : generateOtp();

      await doc.ref.update({
        otpCode,
        otpExpiresAt: Date.now() + OTP_TTL_MS,
      });

      const emailSent = await sendOtpEmail({
        to: cleanEmail,
        name: customer.name,
        code: otpCode,
      });

      return res.status(403).json({
        success: false,
        requireVerification: true,
        emailSent,
        ...(!emailSent ? { devCode: otpCode } : {}),
        message: 'Account not verified',
      });
    }

    const token = signToken({ id: doc.id, ...customer });
    return res.status(200).json({
      success: true,
      data: sanitizeCustomer(doc.id, customer, token),
    });
  } catch (err) {
    return next(err);
  }
}

export async function getCustomerMe(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const userId = req.user?.id;
    if (!userId) {
      return res.status(401).json({ success: false, message: 'Unauthorized' });
    }

    const docSnap = await db.collection('customers').doc(userId).get();
    if (!docSnap.exists) {
      return res.status(404).json({ success: false, message: 'Customer not found' });
    }

    return res.status(200).json({
      success: true,
      data: sanitizeCustomer(docSnap.id, docSnap.data()),
    });
  } catch (err) {
    return next(err);
  }
}

export async function updateCustomerProfile(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const userId = req.user?.id;
    if (!userId) {
      return res.status(401).json({ success: false, message: 'Unauthorized' });
    }

    const docRef = db.collection('customers').doc(userId);
    const docSnap = await docRef.get();
    if (!docSnap.exists) {
      return res.status(404).json({ success: false, message: 'Customer not found' });
    }

    const body = req.body || {};
    const updates = {
      updatedAt: new Date().toISOString(),
    };

    if (body.name !== undefined) {
      const cleanName = String(body.name).trim();
      if (cleanName.length >= 2) {
        updates.name = cleanName;
      }
    }

    if (body.phone !== undefined) {
      updates.phone = String(body.phone).trim();
    }

    if (body.address !== undefined) {
      updates.address = String(body.address).trim();
    }

    if (body.avatar !== undefined) {
      const cleanAvatar = String(body.avatar).trim();
      const isEmpty = cleanAvatar === '';
      const isDataImage =
        /^data:image\/(png|jpe?g|webp);base64,[A-Za-z0-9+/=]+$/i.test(cleanAvatar);
      const isHttpUrl = /^https?:\/\/.+/i.test(cleanAvatar);

      if (!isEmpty && !isDataImage && !isHttpUrl) {
        return res.status(400).json({
          success: false,
          message: 'ទម្រង់រូបភាពមិនត្រឹមត្រូវទេ (គាំទ្រ JPG, PNG, WebP ឬ URL)',
        });
      }
      if (cleanAvatar.length > 350000) {
        return res.status(413).json({
          success: false,
          message: 'ទំហំរូបភាពធំពេក សូមជ្រើសរូបភាពតូចជាងនេះ',
        });
      }
      updates.avatar = cleanAvatar;
    }

    await docRef.update(updates);

    const updated = { ...docSnap.data(), ...updates };
    return res.status(200).json({
      success: true,
      data: sanitizeCustomer(docSnap.id, updated),
    });
  } catch (err) {
    return next(err);
  }
}
