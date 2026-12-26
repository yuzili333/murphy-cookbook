import assert from 'node:assert/strict';

const base = new URL(process.argv[2] ?? 'http://127.0.0.1:18081/murphy/');
assert.ok(base.pathname.endsWith('/murphy/'));
async function probe(path, status, options = {}) {
  const result = await fetch(new URL(path, base), {
    signal: AbortSignal.timeout(10000),
    redirect: 'manual',
    ...options,
  });
  assert.equal(result.status, status, path);
  console.log(status, path);
  return result;
}

for (const route of ['health', 'api/v1/health']) {
  const health = await (await probe(route, 200)).json();
  assert.equal(health.data.service, 'murphy');
}
await probe('api/v1/child-profiles', 404);
await probe('api/v1/debug/llm-logs', 404);
await probe('api/v1/video-config/recipes', 403);
const page = await probe('', 200);
assert.match(page.headers.get('cache-control') ?? '', /no-cache/);
const html = await page.text();
assert.match(html, /<title>Murphy's Cookbook<\/title>/);
const entry = html.match(/src="\/murphy\/(assets\/index-[\w-]+\.js)"/)?.[1];
assert.ok(entry, 'Missing production entry point');
const script = await probe(entry, 200);
assert.match(script.headers.get('content-type') ?? '', /javascript/);
assert.match(script.headers.get('cache-control') ?? '', /immutable/);
await script.body.cancel();
const worker = await probe('sw.js', 200);
assert.match(worker.headers.get('content-type') ?? '', /javascript/);
assert.match(worker.headers.get('cache-control') ?? '', /no-cache/);
const manifest = await worker.text();
assert.ok(manifest.includes(entry));
for (const asset of ['wordmark.png', 'mascot.png', 'badge.png', 'plate.svg']) {
  const path = 'brand/' + asset;
  assert.ok(manifest.includes(path));
  const image = await probe(path, 200);
  assert.match(image.headers.get('content-type') ?? '', /^image\//);
  await image.body.cancel();
}
for (const [name, status] of [
  ['chat/stream', 400],
  ['chat/transcribe', 400],
  ['chat/speech', 400],
]) {
  await probe('api/v1/' + name, status, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: '{}',
  });
}
assert.equal((await probe('index.html', 308)).headers.get('location'), '/murphy/');
await probe('assets/missing-file.js', 404);
await probe('cookbook-video-config', 410);
await probe('legacy', 410);
const catalog = base.hostname === 'lilicoconut.me' || process.argv.includes('--catalog');
for (const recipeName of catalog ? ['番茄炒蛋', '凉拌手撕鸡'] : ['番茄炒蛋']) {
  const result = await probe('api/v1/recipe-videos/match', 200, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ recipeName }),
  });
  if (catalog) {
    const video = (await result.json()).data?.video;
    assert.equal(video?.recipeName, recipeName);
    assert.match(video.videoUrl, /^https:\/\/lilicoconut\.me\/videos\//);
  }
}
