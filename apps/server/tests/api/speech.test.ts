import assert from 'node:assert/strict';
import test, { type TestContext } from 'node:test';
import request from 'supertest';
import { createApp } from '../../app.js';

function setup(t: TestContext, key = 'test-key') {
  const previous = process.env.SILICONFLOW_API_KEY;
  process.env.SILICONFLOW_API_KEY = key;
  t.after(() => {
    if (previous === undefined) delete process.env.SILICONFLOW_API_KEY;
    else process.env.SILICONFLOW_API_KEY = previous;
  });
  const app = createApp();
  return () => request(app).post('/api/v1/chat/speech');
}

test('both locales use the same fixed voice, device limits and private MP3 response', async (t) => {
  const post = setup(t);
  const provider = t.mock.method(globalThis, 'fetch', async () =>
    new Response('ID3audio', { headers: { 'Content-Type': 'audio/mpeg' } }));
  for (const [locale, text] of [['zh', '洗净浆果。'], ['en', 'Wash the berries.']]) {
    const result = await post().send({ text, locale }).expect(200)
      .expect('Cache-Control', 'no-store').expect('Content-Type', /audio\/mpeg/);
    assert.equal(result.body.toString(), 'ID3audio');
    const [url, options] = provider.mock.calls.at(-1)!.arguments;
    assert.equal(url, 'https://api.siliconflow.cn/v1/audio/speech');
    assert.equal(new Headers(options?.headers).get('authorization'), 'Bearer test-key');
    assert.deepEqual(JSON.parse(String(options?.body)), {
      model: 'FunAudioLLM/CosyVoice2-0.5B',
      input: '请用天真活泼的小女孩声音，温柔自然地说。<|endofprompt|>' + text,
      voice: 'FunAudioLLM/CosyVoice2-0.5B:diana',
      response_format: 'mp3',
    });
  }
});

test('rejects invalid and oversized requests before invoking speech synthesis', async (t) => {
  const post = setup(t, '');
  const provider = t.mock.method(globalThis, 'fetch', async () => new Response());
  for (const text of [' ', null, 'x'.repeat(1001)]) await post().send({ text, locale: 'en' }).expect(400);
  await post().send({ text: 'Hello', locale: 'en', voice: 'other' }).expect(400);
  await post().send({ text: 'Hello', locale: 'en' }).expect(503);
  assert.equal(provider.mock.callCount(), 0);
});

test('does not forward provider errors or empty responses', async (t) => {
  const post = setup(t);
  const provider = t.mock.method(globalThis, 'fetch', async () => new Response('private', { status: 401 }));
  const result = await post().send({ text: 'Hello', locale: 'en' }).expect(502);
  assert.deepEqual(result.body, { error: { code: 'SPEECH_FAILED' } });
  provider.mock.mockImplementation(async () => new Response('', { headers: { 'Content-Type': 'audio/mpeg' } }));
  await post().send({ text: 'Hello', locale: 'en' }).expect(502);
});
