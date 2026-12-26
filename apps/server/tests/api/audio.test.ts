import assert from 'node:assert/strict';
import test, { type TestContext } from 'node:test';
import request from 'supertest';
import { createApp } from '../../app.js';

const endpoint = '/api/v1/chat/transcribe';
function client(t: TestContext, key = 'test-key') {
  const previous = process.env.SILICONFLOW_API_KEY;
  process.env.SILICONFLOW_API_KEY = key;
  t.after(() => {
    if (previous === undefined) delete process.env.SILICONFLOW_API_KEY;
    else process.env.SILICONFLOW_API_KEY = previous;
  });
  const server = createApp().listen(0);
  t.after(() => {
    server.close();
  });
  return () => request(server).post(endpoint);
}

function wav(bytes = 32000, metadata = false) {
  const extra = metadata ? Buffer.from('LIST\x05\0\0\0local\0') : Buffer.alloc(0);
  const header = Buffer.from(
    '524946460000000057415645666d74201000000001000100803e0000007d000002001000',
    'hex',
  );
  header.writeUInt32LE(36 + extra.length + bytes, 4);
  const data = Buffer.alloc(8 + bytes);
  data.write('data');
  data.writeUInt32LE(bytes, 4);
  if (bytes) data[8] = 123;
  return Buffer.concat([header, extra, data]);
}

test('60 seconds of mono PCM reach SenseVoice without original filename, metadata or locale', async (t) => {
  const post = client(t);
  const bytes = 60 * 32000;
  const provider = t.mock.method(globalThis, 'fetch', async (url: string, init: RequestInit) => {
    assert.equal(url, 'https://api.siliconflow.cn/v1/audio/transcriptions');
    assert.equal(init.method, 'POST');
    assert.equal(new Headers(init.headers).get('authorization'), 'Bearer test-key');
    const body = init.body as FormData;
    assert.deepEqual([...body.keys()].sort(), ['file', 'model']);
    assert.equal(body.get('model'), 'FunAudioLLM/SenseVoiceSmall');
    const file = body.get('file') as File;
    assert.equal(file.name, 'voice.wav');
    assert.equal(file.type, 'audio/wav');
    assert.ok(Buffer.from(await file.arrayBuffer()).equals(wav(bytes)));
    return Response.json({ text: '  鸡蛋，番茄。  ', private: 'ignored' });
  });
  const result = await post()
    .field('locale', 'zh-CN')
    .field('durationMs', '60000')
    .attach('audio', wav(bytes, true), 'original.wav')
    .expect(200)
    .expect('Cache-Control', 'no-store');
  assert.deepEqual(result.body, { data: { text: '鸡蛋，番茄。' } });
  assert.equal(provider.mock.callCount(), 1);
});

test('rejects malformed uploads and enforces duration from samples even when the client underreports', async (t) => {
  const post = client(t);
  const provider = t.mock.method(globalThis, 'fetch', async () => Response.json({ text: 'oops' }));
  await post().send({ transcript: 'hello' }).expect(400);
  await post().set('Content-Type', 'multipart/form-data').send('invalid').expect(400);
  await post().attach('audio', wav(), 'wrong.mp3').expect(400);
  await post().attach('audio', wav(), 'a.wav').attach('audio', wav(), 'b.wav').expect(400);
  await post().attach('audio', Buffer.alloc(2_000_000), 'large.wav').expect(413);
  await post().field('durationMs', '60001').attach('audio', wav(), 'a.wav').expect(400);
  const stereo = wav();
  stereo.writeUInt16LE(2, 22);
  const truncated = wav();
  truncated.writeUInt32LE(40000, 40);
  for (const data of [Buffer.from('fake'), stereo, truncated, wav(0), wav(3), wav(60 * 32000 + 2)]) {
    await post().field('durationMs', '1').attach('audio', data, 'a.wav').expect(400);
  }
  assert.equal(provider.mock.callCount(), 0);
});

test('missing configuration avoids calling the provider', async (t) => {
  const post = client(t, '');
  const provider = t.mock.method(globalThis, 'fetch', async () => Response.json({ text: 'oops' }));
  await post().attach('audio', wav(), 'a.wav').expect(503);
  assert.equal(provider.mock.callCount(), 0);
});

test('silence, rate limits and service failures return safe errors', async (t) => {
  const post = client(t);
  const responses = [
    Response.json({ text: '  ' }),
    new Response('private', { status: 429 }),
    new Response('private', { status: 401 }),
    Response.json({ text: 1 }),
  ];
  t.mock.method(globalThis, 'fetch', async () => {
    const next = responses.shift();
    if (!next) throw new Error('private');
    return next;
  });
  for (const status of [422, 429, 502, 502, 502]) {
    const result = await post().field('locale', 'en').attach('audio', wav(), 'a.wav').expect(status);
    assert.match(result.body.error.message, /[a-z]/);
    assert.doesNotMatch(result.text, /test-key|private/);
  }
});

test('closing the client request cancels an in-flight transcription', { timeout: 3000 }, async (t) => {
  const post = client(t);
  const pending = post().attach('audio', wav(), 'a.wav');
  await new Promise<void>((resolve) => {
    t.mock.method(globalThis, 'fetch', async (_url: string, init: RequestInit) => {
      pending.abort();
      await new Promise<void>((cancelled) => init.signal!.addEventListener('abort', () => cancelled()));
      resolve();
      throw new Error('aborted');
    });
    pending.end(() => {});
  });
});

test('transcription timeout aborts the provider request and returns 504', { timeout: 3000 }, async (t) => {
  const post = client(t);
  const previous = process.env.MODEL_TIMEOUT_MS;
  process.env.MODEL_TIMEOUT_MS = '10';
  t.after(() => {
    if (previous === undefined) delete process.env.MODEL_TIMEOUT_MS;
    else process.env.MODEL_TIMEOUT_MS = previous;
  });
  t.mock.method(globalThis, 'fetch', async (_url: string, init: RequestInit) => {
    await new Promise<void>((resolve) => init.signal!.addEventListener('abort', () => resolve()));
    throw new Error('aborted');
  });
  await post().attach('audio', wav(), 'a.wav').expect(504);
});
