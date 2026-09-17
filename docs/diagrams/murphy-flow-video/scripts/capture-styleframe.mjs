import { chromium } from 'playwright-core';
import { mkdir } from 'node:fs/promises';
import { fileURLToPath, pathToFileURL } from 'node:url';
import path from 'node:path';

const projectRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const browser = await chromium.launch({
  headless: true,
  executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
});
try {
  const page = await browser.newPage({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 1 });
  await page.goto(pathToFileURL(path.join(projectRoot, 'styleframe.html')).href);
  await page.evaluate(() => document.fonts.ready);
  await mkdir(path.join(projectRoot, 'out', 'styleframe'), { recursive: true });
  const frames = page.locator('.frame');
  for (let index = 0; index < await frames.count(); index++) {
    await frames.nth(index).screenshot({
      path: path.join(projectRoot, 'out', 'styleframe', `frame-${String(index + 1).padStart(2, '0')}.png`),
    });
  }
  await page.close();
} finally {
  await browser.close();
}
