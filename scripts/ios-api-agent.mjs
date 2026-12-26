// Local simulator only. Load credentials at runtime, never from the launchd plist.
import { createApp } from '../apps/server/dist/app.js';
import { loadServerEnv } from '../apps/server/dist/env.js';

loadServerEnv();
const server = createApp().listen(3001, '127.0.0.1');
let misses = 0;
setInterval(async () => {
  try {
    const response = await fetch('http://127.0.0.1:3001/api/v1/health', {
      signal: AbortSignal.timeout(4000),
    });
    if (!response.ok || (await response.json()).data?.service !== 'murphy') throw new Error();
    misses = 0;
  } catch {
    if (++misses >= 3) server.close(() => process.exit(1));
  }
}, 30000).unref();
