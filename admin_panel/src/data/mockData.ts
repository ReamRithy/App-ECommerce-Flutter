export const EXCHANGE_RATE_KHR = 4100;

export function formatUSD(amount: number): string {
  return `$${amount.toFixed(2)}`;
}

export function formatKHR(usdAmount: number): string {
  const riel = Math.round(usdAmount * EXCHANGE_RATE_KHR);
  return `${riel.toLocaleString('en-US')} ៛`;
}

/**
 * Quick-fill credential hints for testing the seeded Firestore `admin_users` accounts.
 * Authentication itself runs against `POST /api/admin/auth/login` with bcrypt + JWT.
 */
export const DEMO_ACCOUNTS: Array<{
  email: string;
  password: string;
  label: string;
  roleTitle: string;
}> = [
  {
    email: 'admin@phumyeung.kh',
    password: 'Password123!',
    label: 'Super Admin',
    roleTitle: 'Full access (Users, Settings, Menu, Orders)',
  },
  {
    email: 'manager@phumyeung.kh',
    password: 'Password123!',
    label: 'Manager',
    roleTitle: 'Operations + Staff (No System Settings)',
  },
  {
    email: 'staff@phumyeung.kh',
    password: 'Password123!',
    label: 'Kitchen Staff',
    roleTitle: 'Orders & Menu only (No Users/Settings)',
  },
];
