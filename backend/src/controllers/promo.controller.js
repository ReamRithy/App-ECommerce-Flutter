export async function validatePromo(req, res, next) {
  try {
    const db = req.app.locals.getDb();
    const cleanCode = String(req.body?.code || '').trim().toUpperCase();
    const subtotal = Number(req.body?.subtotal) || 0;

    if (!cleanCode) {
      return res.status(400).json({
        success: false,
        message: 'សូមបញ្ចូលកូដបញ្ចុះតម្លៃ',
      });
    }

    const doc = await db.collection('promos').doc(cleanCode).get();
    if (!doc.exists) {
      return res.status(404).json({
        success: false,
        message: 'កូដបញ្ចុះតម្លៃមិនត្រឹមត្រូវទេ',
      });
    }

    const promo = doc.data();
    if (promo.active === false) {
      return res.status(400).json({
        success: false,
        message: 'កូដបញ្ចុះតម្លៃនេះផុតកំណត់ហើយ',
      });
    }

    const minSubtotal = Number(promo.minSubtotal) || 0;
    if (subtotal < minSubtotal) {
      return res.status(400).json({
        success: false,
        message: `ត្រូវការចំណាយយ៉ាងតិច $${minSubtotal.toFixed(2)}`,
      });
    }

    return res.status(200).json({
      data: {
        code: cleanCode,
        discount_type: promo.discount_type || 'percentage',
        rate: Number(promo.rate) || 0,
      },
    });
  } catch (err) {
    return next(err);
  }
}
