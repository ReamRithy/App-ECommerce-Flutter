import bcrypt from 'bcryptjs';

export const DEMO_ADMIN_PASSWORD = 'Password123!';

export function validateInitialPassword(password) {
  return typeof password === 'string' && password.length >= 14 && password.length <= 128 &&
    /[A-Z]/.test(password) && /[a-z]/.test(password) && /\d/.test(password) &&
    /[^A-Za-z0-9]/.test(password) && password !== DEMO_ADMIN_PASSWORD;
}

export async function seedAdminUsers(db, profiles, passwords = process.env) {
  const plans = await Promise.all(profiles.map(async (profile) => {
    const ref = db.collection('admin_users').doc(profile.id);
    const [existing, byEmail] = await Promise.all([
      ref.get(), db.collection('admin_users').where('email', '==', profile.email).limit(1).get(),
    ]);
    if (existing.exists || !byEmail.empty) return null;
    const key = `SEED_${profile.role.toUpperCase()}_PASSWORD`;
    const password = passwords[key];
    if (!validateInitialPassword(password)) throw new Error(`${key} must be a unique strong password of 14–128 characters with upper/lowercase, number and symbol`);
    return { ref, profile, password };
  }));
  const missing = plans.filter(Boolean);
  if (new Set(missing.map((plan) => plan.password)).size !== missing.length) throw new Error('Each new admin account must use a different password');
  for (const { ref, profile, password } of missing) {
    const passwordHash = await bcrypt.hash(password, 12);
    await db.runTransaction(async (transaction) => {
      // Create only; never restore seeded passwords, roles or session versions.
      if ((await transaction.get(ref)).exists) return;
      transaction.set(ref, { ...profile, passwordHash, status: 'active', tokenVersion: 1, failedLoginAttempts: 0, lockedUntil: null, createdAt: new Date().toISOString() });
    });
  }
}
