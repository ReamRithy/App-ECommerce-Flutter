import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import path from 'node:path';
import bcrypt from 'bcryptjs';
import { getDb } from '../config/firebase.js';
import { DEMO_ADMIN_PASSWORD } from '../utils/admin-seed.js';

const db = getDb();
try {
  const accounts = await db.collection('admin_users').get();
  const changes = [];
  for (const doc of accounts.docs) {
    const data = doc.data();
    if (await bcrypt.compare(DEMO_ADMIN_PASSWORD, data.passwordHash || '')) {
      changes.push({ id: doc.id, email: data.email, password: `Aa1!${crypto.randomBytes(24).toString('base64url')}`, previousHash: data.passwordHash });
    }
  }
  if (!process.argv.includes('--apply')) {
    console.log(JSON.stringify({ demoPasswordAccounts: changes.length, message: 'Run with --apply to rotate demo passwords and save new credentials locally.' }));
  } else if (changes.length) {
    const directory = path.resolve('.local');
    await fs.mkdir(directory, { recursive: true });
    const output = path.join(directory, `admin-credentials-${Date.now()}.json`);
    // Save securely before changing credentials so an interrupted run cannot
    // lock out the owner. This ignored local file is never logged or uploaded.
    await fs.writeFile(output, JSON.stringify(changes.map(({ previousHash, ...account }) => account), null, 2), { flag: 'wx', mode: 0o600 });
    let updated = 0;
    for (const change of changes) {
      const ref = db.collection('admin_users').doc(change.id);
      const passwordHash = await bcrypt.hash(change.password, 12);
      const rotated = await db.runTransaction(async (transaction) => {
        const current = await transaction.get(ref);
        if (!current.exists || current.data().passwordHash !== change.previousHash) return false;
        transaction.update(ref, { passwordHash, tokenVersion: (Number(current.data().tokenVersion) || 1) + 1, failedLoginAttempts: 0, lockedUntil: null, passwordChangedAt: new Date().toISOString() });
        return true;
      });
      if (rotated) updated++;
    }
    console.log(JSON.stringify({ rotatedAccounts: updated, credentialsFile: output }));
  } else {
    console.log(JSON.stringify({ rotatedAccounts: 0, message: 'No demo passwords remain.' }));
  }
} finally {
  await db.terminate();
}
