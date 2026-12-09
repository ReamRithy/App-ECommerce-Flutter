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

    const cleanCurrency = String(currency).toUpperCase() === 'USD' ? 'USD' : 'KHR';
    const numericAmount = Number(amount);
    const maxAmount = cleanCurrency === 'USD' ? 10000 : 50000000;
    if (!Number.isFinite(numericAmount) || numericAmount <= 0 || numericAmount > maxAmount) {
      return res.status(400).json({
        success: false,
        message: 'ចំនួនទឹកប្រាក់មិនត្រឹមត្រូវទេ',
      });
    }

    const result = await generateKhqrPayload({
      amount: numericAmount,
      currency: cleanCurrency,
      billNumber: String(billNumber).slice(0, 25),
      storeLabel,
    });

    await db
      .collection('khqr_transactions')
      .doc(result.md5)
      .set({
        md5: result.md5,
        billNumber: String(billNumber).slice(0, 25),
        amount: result.amount,
        currency: cleanCurrency,
        isPaid: false,
        usedForOrderId: null,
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

    if (!/^[a-f0-9]{32}$/i.test(md5)) {
      return res.status(400).json({
        success: false,
        message: 'Invalid md5 parameter',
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
            transactionHash: checkResult.data?.hash || null,
          },
          { merge: true },
        );
    }

    return res.status(200).json(checkResult);
  } catch (err) {
    return next(err);
  }
}
