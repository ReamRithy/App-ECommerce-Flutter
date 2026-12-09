export const EXCHANGE_RATE_KHR = 4100;

export function formatUSD(amount: number): string {
  return `$${amount.toFixed(2)}`;
}

export function formatKHR(usdAmount: number): string {
  const riel = Math.round(usdAmount * EXCHANGE_RATE_KHR);
  return `${riel.toLocaleString('en-US')} ៛`;
}
