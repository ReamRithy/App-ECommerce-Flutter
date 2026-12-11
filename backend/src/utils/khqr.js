import { BakongKHQR, IndividualInfo, khqrData } from 'bakong-khqr';
import QRCode from 'qrcode';
import { env } from '../config/env.js';

const BAKONG_CHECK_URL =
  'https://api-bakong.nbc.gov.kh/v1/check_transaction_by_md5';

/**
 * Generates an official EMVCo Bakong KHQR payload, MD5 hash, and optional PNG data URI.
 */
export async function generateKhqrPayload({
  amount,
  currency = 'KHR',
  billNumber = '',
  storeLabel = env.bakongMerchantName,
}) {
  const isUsd = String(currency).toUpperCase() === 'USD';
  const numericAmount = Math.max(isUsd ? 0.01 : 100, Number(amount) || 100);
  const khqrCurrency = isUsd ? khqrData.currency.usd : khqrData.currency.khr;

  const optionalData = {
    currency: khqrCurrency,
    amount: isUsd ? Number(numericAmount.toFixed(2)) : Math.round(numericAmount),
    billNumber: String(billNumber).slice(0, 25),
    storeLabel: String(storeLabel || env.bakongMerchantName).slice(0, 25),
    terminalLabel: 'MobileApp',
    expirationTimestamp: Date.now() + 2 * 60 * 1000,
  };

  const info = new IndividualInfo(
    env.bakongAccountId,
    env.bakongMerchantName,
    env.bakongMerchantCity,
    optionalData,
  );

  const khqr = new BakongKHQR();
  const result = khqr.generateIndividual(info);

  if (!result || result.status?.code !== 0 || !result.data?.qr) {
    throw new Error(
      result?.status?.message || 'Failed to generate Bakong KHQR string',
    );
  }

  const qr = result.data.qr;
  const md5 = result.data.md5;
  const qrImage = await QRCode.toDataURL(qr, {
    width: 320,
    margin: 1,
    errorCorrectionLevel: 'M',
  });

  return {
    qr,
    md5,
    qrImage,
    amount: optionalData.amount,
    merchantName: env.bakongMerchantName,
  };
}

/**
 * Checks transaction status with NBC Bakong Open API by MD5 hash.
 * Handles rate limits (HTTP 429 or errorCode 17) gracefully.
 */
export async function checkBakongMd5(md5) {
  if (!env.bakongToken) {
    return {
      isPaid: false,
      success: false,
      responseCode: 1,
      isRateLimited: false,
      errorCode: null,
      data: null,
      message: 'BAKONG_TOKEN is not configured',
    };
  }

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 10000);

  try {
    const res = await fetch(BAKONG_CHECK_URL, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${env.bakongToken}`,
      },
      body: JSON.stringify({ md5 }),
      signal: controller.signal,
    });

    if (res.status === 429) {
      return {
        isPaid: false,
        success: false,
        responseCode: 1,
        isRateLimited: true,
        errorCode: 17,
        data: null,
      };
    }

    const body = await res.json();
    const isRateLimited = body?.errorCode === 17;
    const hasHash = Boolean(body?.data?.hash);
    const isPaid = res.ok && !isRateLimited && body?.responseCode === 0 && hasHash;

    return {
      isPaid,
      success: isPaid,
      responseCode: body?.responseCode ?? 1,
      isRateLimited,
      errorCode: body?.errorCode ?? null,
      data: body?.data ?? null,
    };
  } finally {
    clearTimeout(timeout);
  }
}
