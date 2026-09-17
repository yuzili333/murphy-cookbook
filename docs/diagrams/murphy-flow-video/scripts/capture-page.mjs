// Adapted from video-shotcraft/assets/scripts/capture-template.mjs for the
// static Archify diagram. The checked-in HTML is never modified.
import { chromium } from 'playwright-core';
import { mkdir, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import path from 'node:path';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const textureDir = path.join(root, 'public', 'textures');
const layoutPath = path.join(root, 'src', 'layout.json');
const pageURL = 'http://127.0.0.1:4319/murphy-ipad-user-workflow.html?theme=dark';
const targetNodes = ['chat', 'input', 'confirm', 'recommend', 'recipe'];
const targetEdges = ['chat-input', 'input-confirm', 'confirm-recommend', 'recommend-recipe'];

await mkdir(textureDir, { recursive: true });
await mkdir(path.dirname(layoutPath), { recursive: true });
const browser = await chromium.launch({
  headless: true,
  executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
});
try {
  const page = await browser.newPage({
    viewport: { width: 1920, height: 1080 },
    deviceScaleFactor: 2,
  });
  await page.goto(pageURL, { waitUntil: 'domcontentloaded' });
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(600);
  await page.evaluate(() => {
    const html = document.documentElement;
    html.setAttribute('data-theme', 'dark');
    html.setAttribute('data-preset', 'signal-flow');
    html.setAttribute('data-motion', 'still');
    document.querySelector('svg[role="img"]')?.setAttribute('data-preset', 'signal-flow');
  });
  await page.waitForTimeout(300);
  const state = await page.evaluate(() => ({
    theme: document.documentElement.getAttribute('data-theme'),
    preset: document.documentElement.getAttribute('data-preset'),
    svgPreset: document.querySelector('svg[role="img"]')?.getAttribute('data-preset'),
  }));
  if (state.theme !== 'dark' || state.preset !== 'signal-flow' || state.svgPreset !== 'signal-flow') {
    throw new Error(`Unexpected page state: ${JSON.stringify(state)}`);
  }

  await page.screenshot({ path: path.join(textureDir, 'diagram-full.png'), fullPage: true });
  const layout = await page.evaluate(({ nodes, edges }) => {
    const box = (element) => {
      const rect = element.getBoundingClientRect();
      return { x: rect.x + window.scrollX, y: rect.y + window.scrollY, w: rect.width, h: rect.height };
    };
    const svg = document.querySelector('svg[role="img"]');
    if (!svg) throw new Error('Diagram SVG missing');
    const svgBox = box(svg);
    const nodeBoxes = Object.fromEntries(nodes.map((id) => {
      const el = document.querySelector(`svg g[data-node-id="${id}"]`);
      if (!el) throw new Error(`Node ${id} missing`);
      return [id, box(el)];
    }));
    const edgePaths = Object.fromEntries(edges.map((id) => {
      const el = document.querySelector(`svg path[data-edge-id="${id}"]`);
      if (!el) throw new Error(`Edge ${id} missing`);
      return [id, { d: el.getAttribute('d'), points: el.getAttribute('data-composition-points'), ...box(el) }];
    }));
    return {
      pageW: window.innerWidth,
      pageH: document.documentElement.scrollHeight,
      state: {
        theme: document.documentElement.getAttribute('data-theme'),
        preset: document.documentElement.getAttribute('data-preset'),
      },
      svg: { ...svgBox, viewBox: svg.getAttribute('viewBox') },
      nodes: nodeBoxes,
      edges: edgePaths,
    };
  }, { nodes: targetNodes, edges: targetEdges });
  for (const id of targetNodes) {
    const node = page.locator(`svg g[data-node-id="${id}"]`);
    await node.screenshot({ path: path.join(textureDir, `node-${id}.png`), omitBackground: true });
  }
  await writeFile(layoutPath, `${JSON.stringify(layout, null, 2)}\n`);
  console.log(JSON.stringify({ texture: path.join(textureDir, 'diagram-full.png'), layout: layoutPath, state, pageH: layout.pageH, nodes: targetNodes.length, edges: targetEdges.length }));
  await page.close();
} finally {
  await browser.close();
}
