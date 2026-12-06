import fs from 'node:fs';
import path from 'node:path';
import admin from 'firebase-admin';
import { env } from './env.js';

let firestoreInstance = null;

function loadServiceAccount() {
  if (env.firebaseServiceAccountJson.trim()) {
    return JSON.parse(env.firebaseServiceAccountJson);
  }

  const resolvedPath = path.resolve(process.cwd(), env.firebaseServiceAccountPath);
  if (fs.existsSync(resolvedPath)) {
    return JSON.parse(fs.readFileSync(resolvedPath, 'utf8'));
  }

  return null;
}

/**
 * Returns the initialized Cloud Firestore instance (Firebase Spark Free Plan).
 */
export function getDb() {
  if (firestoreInstance) {
    return firestoreInstance;
  }

  if (admin.apps.length === 0) {
    const serviceAccount = loadServiceAccount();
    if (!serviceAccount) {
      throw new Error(
        'Firebase credentials not found. Set FIREBASE_SERVICE_ACCOUNT_JSON or place serviceAccountKey.json in backend/.',
      );
    }
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
    });
  }

  firestoreInstance = admin.firestore();
  return firestoreInstance;
}
