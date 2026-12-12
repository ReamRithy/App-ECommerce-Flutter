import { fileURLToPath } from 'node:url';
import { defineConfig, loadEnv } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig(({ mode }) => {
  // Keep local API requests on the dashboard's origin and follow backend/.env.
  const backendEnv = loadEnv(
    mode,
    fileURLToPath(new URL('../backend', import.meta.url)),
    'PORT',
  );
  const backendPort = Number(backendEnv.PORT) || 5000;

  return {
    plugins: [react()],
    server: {
      port: 5173,
      proxy: {
        '/images': {
          target: `http://127.0.0.1:${backendPort}`,
        },
        '/api': {
          target: `http://127.0.0.1:${backendPort}`,
        },
      },
    },
  };
});
