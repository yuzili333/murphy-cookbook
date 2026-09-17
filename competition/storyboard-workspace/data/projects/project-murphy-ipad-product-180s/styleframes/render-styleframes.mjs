import { createRequire } from 'node:module';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const repositoryRoot = process.cwd();
const require = createRequire(path.join(repositoryRoot, 'apps/frontend/package.json'));
const { chromium } = require('@playwright/test');
const base = path.join(
  repositoryRoot,
  'competition/storyboard-workspace/data/projects/project-murphy-ipad-product-180s/styleframes',
);
const browser = await chromium.launch({ headless: true });
const page = await browser.newPage({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 1 });
await page.goto(pathToFileURL(path.join(base, 'direction-a.html')).href);
await page.locator('.screen img').first().waitFor({ state: 'visible' });
for (const [id, filename] of [
  ['frame-market', '01-market.png'],
  ['frame-language', '02-language.png'],
  ['frame-photo-entry', '03-photo-entry.png'],
  ['frame-recipe-nutrition', '04-recipe-nutrition.png'],
  ['frame-school-endcard', '05-school-endcard.png'],
]) {
  const frame = page.locator(`#${id}`);
  await frame.scrollIntoViewIfNeeded();
  const box = await frame.boundingBox();
  if (!box) throw new Error(`Missing styleframe: ${id}`);
  await page.screenshot({
    path: path.join(base, filename),
    clip: { x: Math.round(box.x), y: Math.round(box.y), width: 1920, height: 1080 },
    animations: 'disabled',
  });
  console.log(filename);
}
await browser.close();
