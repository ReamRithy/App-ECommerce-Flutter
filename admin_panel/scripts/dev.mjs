import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { setTimeout as delay } from 'node:timers/promises';
import { createServer, loadEnv } from 'vite';

const adminDirectory = fileURLToPath(new URL('../', import.meta.url));
const backendDirectory = fileURLToPath(new URL('../../backend/', import.meta.url));
const port = Number(loadEnv('development', backendDirectory, 'PORT').PORT) || 5000;
const healthUrl = `http://127.0.0.1:${port}/api/health`;
const apiOverride = loadEnv('development', adminDirectory, 'VITE_API_URL').VITE_API_URL;
const usesRemoteApi = /^https?:\/\//i.test(apiOverride || '');
let backend;
let starting;
let vite;
let stopping = false;

async function backendIsReady() {
  try {
    const response = await fetch(healthUrl, { signal: AbortSignal.timeout(1000) });
    const data = await response.json();
    return response.ok && data.ok === true && data.db === 'firestore';
  } catch {
    return false;
  }
}

async function ensureBackend() {
  if (usesRemoteApi || stopping) return;
  if (starting) return starting;
  starting = (async () => {
    if (await backendIsReady()) return;
    if (!backend || backend.exitCode !== null || backend.signalCode !== null) {
      console.log(`[dev] Starting local API on port ${port}...`);
      backend = spawn(process.execPath, ['src/server.js'], {
        cwd: backendDirectory,
        stdio: 'inherit',
        windowsHide: true,
      });
      backend.on('error', (error) => console.error('[dev] Backend process error:', error.message));
    }
    for (let attempt = 0; attempt < 50; attempt++) {
      if (backend.exitCode !== null || backend.signalCode !== null) {
        throw new Error('Backend exited. Check backend dependencies, .env and the port shown above.');
      }
      if (await backendIsReady()) return;
      await delay(200);
    }
    throw new Error('The local backend did not become ready. Check its startup output.');
  })();
  try {
    await starting;
  } finally {
    starting = null;
  }
}

async function stop(code = 0) {
  if (stopping) return;
  stopping = true;
  try {
    await vite?.close();
  } finally {
    // Never stop a backend that was already running before this command.
    if (backend && backend.exitCode === null) backend.kill();
    process.exitCode = code;
  }
}

process.once('SIGINT', () => void stop());
process.once('SIGTERM', () => void stop());
process.once('exit', () => { if (backend && backend.exitCode === null) backend.kill(); });

try {
  await ensureBackend();
  vite = await createServer({
    root: adminDirectory,
    configFile: fileURLToPath(new URL('../vite.config.ts', import.meta.url)),
    plugins: [{
      name: 'local-api-lifecycle',
      configureServer(server) {
        // Recover the API before forwarding a request if a separate backend
        // terminal was closed. Concurrent requests share one startup promise.
        server.middlewares.use((req, res, next) => {
          if (usesRemoteApi || !/^\/api(?:\/|\?|$)/.test(req.url || '')) return next();
          void ensureBackend().then(() => next()).catch((error) => {
            console.error('[dev]', error.message);
            res.writeHead(503, { 'Content-Type': 'application/json' });
            res.end(JSON.stringify({ message: 'Server unavailable. Please try again shortly.' }));
          });
        });
      },
    }],
  });
  await vite.listen();
  vite.printUrls();
} catch (error) {
  console.error('[dev]', error.message);
  await stop(1);
}
