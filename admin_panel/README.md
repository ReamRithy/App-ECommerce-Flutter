# Admin dashboard

The dashboard uses the Node.js backend and Firebase admin accounts.

1. Configure the backend following [its setup guide](../backend/README.md).
2. Run `npm install` from `backend` once to install the API dependencies.
3. In a terminal, run `npm install` then `npm run dev` from `admin_panel`.
4. Open http://localhost:5173/dashboard and sign in with your admin account.

API requests use `/api`, and uploaded dish images use `/images`. Vite forwards both to the `PORT` configured in
`backend/.env`, defaulting to `5000`. If that port is occupied, set another port
(for example `PORT=5001`) in `backend/.env` and restart both development servers.

`npm run dev` starts the local backend when needed and keeps it available for
API requests. Keep that terminal open while using the dashboard. A backend that
was already running is reused and is not stopped when the dashboard closes.
For a separate frontend-only terminal, use `npm run dev:ui`. When `VITE_API_URL`
points to an external API, the local backend is not started.

For a fresh development database, set the three distinct `SEED_*_PASSWORD`
variables described in `backend/.env.example` before running `npm run seed`.
Seeding creates missing admin accounts and preserves existing admin credentials.
To replace old demo passwords, run `npm run rotate-demo-passwords -- --apply`
in `backend`; new credentials are saved to an ignored local `.local` file.

For production, configure your web server to forward `/api` and `/images` to the backend.
Alternatively, set `VITE_API_URL` before building to use a separate API URL;
configure the backend's allowed origins and session cookies for that deployment.
