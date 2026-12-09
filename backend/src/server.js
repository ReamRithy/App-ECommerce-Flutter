import { createApp } from './app.js';
import { env } from './config/env.js';

const app = createApp();

app.listen(env.port, () => {
  console.log(`Phum Yeung Firebase API running on http://localhost:${env.port}/api`);
});
