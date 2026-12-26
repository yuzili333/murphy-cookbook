import type { Express } from 'express';
import multer from 'multer';

const sampleRate = 16_000;
const bytesPerSecond = sampleRate * 2;
const maxSeconds = 60;
const maxPcmBytes = bytesPerSecond * maxSeconds;
const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: maxPcmBytes + 64 * 1024,
    files: 1,
    fields: 2,
    fieldNameSize: 32,
    fieldSize: 64,
    parts: 4,
  },
}).single('audio');

// iOS can add padded chunks before the samples. Forward only a fresh WAV header and PCM.
function cleanWave(wave: Buffer) {
  if (
    wave.length < 44 ||
    wave.toString('latin1', 0, 4) !== 'RIFF' ||
    wave.readUInt32LE(4) !== wave.length - 8 ||
    wave.toString('latin1', 8, 12) !== 'WAVE'
  )
    return;

  let format: Buffer | undefined;
  let samples: Buffer | undefined;
  for (let offset = 12; offset < wave.length;) {
    if (offset + 8 > wave.length) return;
    const id = wave.toString('latin1', offset, offset + 4);
    const size = wave.readUInt32LE(offset + 4);
    const start = offset + 8;
    offset = start + size + (size % 2);
    if (offset > wave.length) return;
    if (id === 'fmt ') {
      if (
        format ||
        size < 16 ||
        wave.readUInt16LE(start) !== 1 || // LPCM
        wave.readUInt16LE(start + 2) !== 1 || // mono
        wave.readUInt32LE(start + 4) !== sampleRate ||
        wave.readUInt32LE(start + 8) !== bytesPerSecond ||
        wave.readUInt16LE(start + 12) !== 2 ||
        wave.readUInt16LE(start + 14) !== 16
      )
        return;
      format = wave.subarray(start, start + 16);
    } else if (id === 'data') {
      if (samples || !size || size % 2 || size > maxPcmBytes) return;
      samples = wave.subarray(start, start + size);
    }
  }
  if (!format || !samples) return;
  const header = Buffer.alloc(44);
  header.write('RIFF');
  header.writeUInt32LE(samples.length + 36, 4);
  header.write('WAVEfmt ', 8);
  header.writeUInt32LE(16, 16);
  format.copy(header, 20);
  header.write('data', 36);
  header.writeUInt32LE(samples.length, 40);
  return new Blob([header, new Uint8Array(samples)], { type: 'audio/wav' });
}

export function registerAudio(app: Express) {
  app.post('/api/v1/chat/transcribe', async (req, res) => {
    res.set('Cache-Control', 'no-store');
    function fail(status: number, code: string, en: string, zh: string) {
      const english = typeof req.body?.locale === 'string' && /^en(-|$)/i.test(req.body.locale);
      res.status(status).json({ error: { code, message: english ? en : zh } });
    }
    try {
      await new Promise<void>((resolve, reject) =>
        upload(req, res, (err) => (err ? reject(err) : resolve())),
      );
    } catch (err) {
      const large = err instanceof multer.MulterError && err.code === 'LIMIT_FILE_SIZE';
      return fail(large ? 413 : 400, 'INVALID_ARGUMENT', 'Invalid audio upload.', '录音上传失败。');
    }
    const duration = req.body?.durationMs;
    const validDuration =
      duration === undefined ||
      (typeof duration === 'string' && Number(duration) > 0 && Number(duration) <= maxSeconds * 1000);
    const wave = req.file && /^audio\/(x-)?wav(e)?$/.test(req.file.mimetype) && cleanWave(req.file.buffer);
    if (!wave || !validDuration) {
      return fail(
        400,
        'INVALID_ARGUMENT',
        'Use a mono 16 kHz, 16-bit WAV up to 60 seconds.',
        '请上传不超过 60 秒的单声道 16 kHz、16 位 WAV 录音。',
      );
    }
    const key = process.env.SILICONFLOW_API_KEY?.trim();
    if (!key)
      return fail(503, 'MODEL_PROVIDER_NOT_CONFIGURED', 'Voice input is unavailable.', '语音输入暂不可用。');
    if (res.destroyed) return;

    const ms = Number(process.env.MODEL_TIMEOUT_MS);
    const timeout = AbortSignal.timeout(Number.isInteger(ms) && ms > 0 && ms <= 2_147_483_647 ? ms : 45_000);
    const signal = res.locals.signal ? AbortSignal.any([timeout, res.locals.signal]) : timeout;
    try {
      const body = new FormData();
      body.set('model', 'FunAudioLLM/SenseVoiceSmall');
      body.set('file', wave, 'voice.wav');
      const response = await fetch('https://api.siliconflow.cn/v1/audio/transcriptions', {
        method: 'POST',
        headers: { Authorization: 'Bearer ' + key },
        body,
        signal,
        redirect: 'error',
      });
      if (!response.ok) {
        await response.body?.cancel();
        if (response.status === 429)
          return fail(429, 'RATE_LIMITED', 'Please try again later.', '请稍后重试。');
        throw new Error();
      }
      const result = (await response.json()) as { text?: unknown };
      signal.throwIfAborted();
      if (typeof result.text !== 'string') throw new Error();
      const text = result.text.trim();
      if (!text) return fail(422, 'NO_SPEECH', 'Please speak again.', '没听清，请再说一次。');
      res.json({ data: { text } });
    } catch {
      if (res.destroyed) return;
      return fail(
        timeout.aborted ? 504 : 502,
        'TRANSCRIPTION_FAILED',
        'Voice input failed. Please retry.',
        '语音识别失败，请重试。',
      );
    }
  });
}
