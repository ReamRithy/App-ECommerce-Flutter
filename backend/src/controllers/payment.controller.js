import { checkBakongMd5, generateKhqrPayload } from '../utils/khqr.js';

export async function generateBakongKhqr(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const {
      amount = 100,
      currency = 'KHR',
      billNumber = '',
      storeLabel,
    } = req.body || {};

    const result = await generateKhqrPayload({
      amount,
      currency,
      billNumber,
      storeLabel,
    });

    await db
      .collection('khqr_transactions')
      .doc(result.md5)
      .set({
        md5: result.md5,
        billNumber: String(billNumber),
        amount: result.amount,
        currency: String(currency).toUpperCase(),
        isPaid: false,
        createdAt: new Date().toISOString(),
      });

    return res.status(200).json({ data: result });
  } catch (err) {
    return next(err);
  }
}

export async function checkBakongPayment(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const md5 = String(req.body?.md5 || '').trim();

    if (!md5) {
      return res.status(400).json({
        success: false,
        message: 'Missing md5 parameter',
      });
    }

    const checkResult = await checkBakongMd5(md5);

    if (checkResult.isPaid) {
      await db
        .collection('khqr_transactions')
        .doc(md5)
        .set(
          {
            isPaid: true,
            paidAt: new Date().toISOString(),
          },
          { merge: true },
        );
    }

    return res.status(200).json(checkResult);
  } catch (err) {
    return next(err);
  }
}
