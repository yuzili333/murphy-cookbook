import { defineConfig } from '@playwright/test';

// Live tests use the deployed client and can incur model charges.
const live = process.env.MURPHY_LIVE_WEB === '1';

export default defineConfig({
  testDir: './tests/e2e',
  testIgnore: live ? [] : ['**/live.spec.ts'],
  timeout: live ? 180_000 : 30_000,
  workers: live ? 1 : undefined,
  expect: { timeout: live ? 30_000 : 5_000 },
  use: {
    baseURL: live
      ? process.env.MURPHY_WEB_URL || 'https://lilicoconut.me/murphy/'
      : 'http://127.0.0.1:43179/murphy/',
    locale: 'en-US',
    headless: true,
    actionTimeout: live ? 30_000 : 5000,
    channel: live ? 'chrome' : undefined,
  },
  webServer: live
    ? undefined
    : {
        command: 'pnpm build && pnpm preview --host 127.0.0.1 --port 43179 --strictPort',
        env: { MURPHY_E2E: '1' },
        port: 43179,
        timeout: 60_000,
      },
});
