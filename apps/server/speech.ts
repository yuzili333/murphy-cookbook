import type { Express } from 'express';
import { z } from 'zod';

const speechInput = z.object({
  text: z.string().trim().min(1).max(1000),
  locale: z.enum(['zh', 'en']),
}).strict();

const model = 'FunAudioLLM/CosyVoice2-0.5B';
const direction = '请用天真活泼的小女孩声音，温柔自然地说。<|endofprompt|>';

export function registerSpeech(app: Express) {
  app.post('/api/v1/chat/speech', async (req, res) => {
    res.set('Cache-Control', 'no-store');
    const input = speechInput.safeParse(req.body);
    if (!input.success) {
      res.status(400).json({ error: { code: 'INVALID_SPEECH_INPUT' } });
      return;
    }
    const key = process.env.SILICONFLOW_API_KEY?.trim();
    if (!key) {
      res.status(503).json({ error: { code: 'SPEECH_UNAVAILABLE' } });
      return;
    }
    const timeout = AbortSignal.timeout(10000);
    const signal = AbortSignal.any([res.locals.signal, timeout]);
    try {
      // CosyVoice detects spoken language from the text. Keep its prompt boundary server-side.
      const text = input.data.text.replaceAll('<|endofprompt|>', '');
      const response = await fetch('https://api.siliconflow.cn/v1/audio/speech', {
        method: 'POST',
        redirect: 'error',
        signal,
        headers: { Authorization: 'Bearer ' + key, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          model,
          input: direction + text,
          voice: model + ':diana',
          response_format: 'mp3',
        }),
      });
      if (!response.ok || !response.headers.get('content-type')?.startsWith('audio/mpeg')) {
        await response.body?.cancel();
        throw new Error('Speech unavailable');
      }
      const audio = Buffer.from(await response.arrayBuffer());
      signal.throwIfAborted();
      if (!audio.length) throw new Error('Empty speech');
      res.type('audio/mpeg').send(audio);
    } catch {
      if (!res.destroyed) res.status(timeout.aborted ? 504 : 502).json({ error: { code: 'SPEECH_FAILED' } });
    }
  });
}
