import { MediaActivity } from './ReplyActivity';
import { useEffect, useLayoutEffect, useRef, useState } from 'react';
import { ArrowUp, Microphone, Plus, Stop, Trash, Waveform, X } from '@phosphor-icons/react';
import { transcribe, uploadIngredientImage } from '../lib/api';
import type { IngredientItem } from '../types';
import { translate, type Locale } from './data';
import { useMediaUrl } from './chatMedia';
import './composer.css';

type Props = {
  draft: string;
  setDraft: (s: string) => void;
  busy: boolean;
  stop: () => void;
  send: (text: string, photos: Blob[], audio: Blob | undefined, ingredients: IngredientItem[]) => void;
  locale: Locale;
  online: boolean;
  active: boolean;
};

type Photo = {
  id: number;
  file: File;
  jpeg?: File;
  foods: IngredientItem[];
  state: 'pending' | 'failed' | 'review' | 'ready';
};

async function compress(file: File) {
  const image = await createImageBitmap(file);
  const scale = Math.min(1, 1280 / Math.max(image.width, image.height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.round(image.width * scale));
  canvas.height = Math.max(1, Math.round(image.height * scale));
  try {
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error();
    ctx.fillStyle = '#fff';
    ctx.fillRect(0, 0, canvas.width, canvas.height);
    ctx.drawImage(image, 0, 0, canvas.width, canvas.height);
  } finally {
    image.close();
  }
  // Only canvas pixels leave the device. Discard EXIF, GPS and original filenames.
  const jpeg = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, 'image/jpeg', 0.82));
  if (!jpeg) throw new Error();
  return new File([jpeg], 'ingredients.jpg', { type: 'image/jpeg' });
}

function Thumbnail({ file }: { file: File }) {
  const url = useMediaUrl(file);
  return url ? <img src={url} alt="" width={82} height={64} /> : null;
}

// Decode the browser's native recording format at 16 kHz before mixing down to PCM16.
async function toWave(recorded: Blob) {
  const rate = 16_000;
  const context = new OfflineAudioContext(1, 1, rate);
  const decoded = await context.decodeAudioData(await recorded.arrayBuffer());
  const count = Math.min(rate * 60, decoded.length);
  if (!count) throw new Error();
  const channels = Array.from({ length: decoded.numberOfChannels }, (_, i) => decoded.getChannelData(i));
  const wave = new DataView(new ArrayBuffer(44 + count * 2));
  const write = (offset: number, text: string) =>
    [...text].forEach((c, i) => wave.setUint8(offset + i, c.charCodeAt(0)));
  write(0, 'RIFF');
  wave.setUint32(4, 36 + count * 2, true);
  write(8, 'WAVEfmt ');
  wave.setUint32(16, 16, true);
  wave.setUint16(20, 1, true);
  wave.setUint16(22, 1, true);
  wave.setUint32(24, rate, true);
  wave.setUint32(28, rate * 2, true);
  wave.setUint16(32, 2, true);
  wave.setUint16(34, 16, true);
  write(36, 'data');
  wave.setUint32(40, count * 2, true);
  for (let i = 0; i < count; i++) {
    let sum = 0;
    for (const channel of channels) sum += channel[i];
    const sample = Math.max(-1, Math.min(1, sum / channels.length));
    wave.setInt16(44 + i * 2, Math.round(sample * (sample < 0 ? 32768 : 32767)), true);
  }
  return new Blob([wave.buffer], { type: 'audio/wav' });
}

type Recognition = {
  lang: string;
  start(): void;
  stop(): void;
  abort(): void;
  onresult: (e: { results: { transcript: string }[][] }) => void;
  onerror: () => void;
  onend: () => void;
};
type Capture = { cancel: () => void; finish: () => void };

export function ChatComposer({ draft, setDraft, busy, stop, send, locale, online, active }: Props) {
  const t = translate(locale);
  const input = useRef<HTMLTextAreaElement>(null);
  const picker = useRef<HTMLInputElement>(null);
  const nextPhoto = useRef(0);
  const [photos, setPhotos] = useState<Photo[]>([]);
  const [dragging, setDragging] = useState(false);
  const [notice, setNotice] = useState('');
  const [audio, setAudio] = useState<Blob>();
  const [transcript, setTranscript] = useState('');
  const [voiceState, setVoiceState] = useState<'pending' | 'failed' | 'ready'>('ready');
  const [mode, setMode] = useState<'idle' | 'dictating' | 'requesting' | 'recording' | 'encoding'>('idle');
  const [meter, setMeter] = useState({ seconds: 0, levels: [] as number[] });
  const capture = useRef<Capture | null>(null);
  const hold = useRef<number | undefined>(undefined);
  const held = useRef(false);
  const preview = useRef<HTMLAudioElement>(null);
  const voiceUrl = useMediaUrl(audio);
  const offline = t('Reconnect and retry.', '请联网后重试。');

  useLayoutEffect(() => {
    const field = input.current;
    if (!field || !active) return;
    field.style.height = 'auto';
    field.style.height = field.scrollHeight + 'px';
  }, [draft, active]);

  function addPhotos(files: FileList) {
    const images = Array.from(files).filter((f) => f.type.startsWith('image/') && f.type !== 'image/svg+xml');
    setNotice(
      !images.length
        ? t('Choose a photo.', '请选择照片。')
        : images.length + photos.length > 5
          ? t('Up to five photos per message.', '每条消息最多添加五张照片。')
          : '',
    );
    const additions: Photo[] = images.slice(0, 5).map((file) => ({
      file,
      id: nextPhoto.current++,
      foods: [],
      state: 'pending',
    }));
    setPhotos((previous) => [...previous, ...additions].slice(0, 5));
  }

  function patch(id: number, data: Partial<Photo>) {
    setPhotos((previous) => previous.map((p) => (p.id === id ? { ...p, ...data } : p)));
  }

  // Queue one request at a time to leave capacity for other model calls.
  const pending = photos.find((photo) => photo.state === 'pending');
  useEffect(() => {
    if (!pending || !active) return;
    const { id, file, jpeg } = pending;
    const controller = new AbortController();
    const { signal } = controller;
    async function identify() {
      try {
        const image = jpeg ?? (await compress(file));
        if (signal.aborted) return;
        if (!jpeg) patch(id, { file: image, jpeg: image });
        if (!online) throw new Error();
        const response = await uploadIngredientImage(image, locale, signal);
        if (signal.aborted) return;
        const foods = response.ingredients.filter((item) => item.name.trim());
        const uncertain = foods.some((item) => (item.confidence ?? 0) < 0.7);
        patch(id, { foods, state: !foods.length ? 'failed' : uncertain ? 'review' : 'ready' });
      } catch {
        if (!signal.aborted) patch(id, { state: 'failed' });
      }
    }
    void identify();
    return () => controller.abort();
  }, [pending?.id, locale, online, active]);

  useEffect(() => {
    if (!audio || !active || voiceState !== 'pending') return;
    if (!online) {
      setVoiceState('failed');
      return;
    }
    const controller = new AbortController();
    transcribe(audio, locale, controller.signal)
      .then((value) => {
        if (controller.signal.aborted) return;
        setTranscript(value.trim());
        setVoiceState(value.trim() ? 'ready' : 'failed');
      })
      .catch(() => {
        if (!controller.signal.aborted) setVoiceState('failed');
      });
    return () => controller.abort();
  }, [audio, voiceState, active, locale, online]);

  useEffect(() => {
    if (!active) return;
    const cancel = () => {
      clearTimeout(hold.current);
      capture.current?.cancel();
      preview.current?.pause();
    };
    const hide = () => {
      if (document.hidden) cancel();
    };
    document.addEventListener('visibilitychange', hide);
    return () => {
      document.removeEventListener('visibilitychange', hide);
      cancel();
    };
  }, [active]);

  function dictate() {
    if (mode === 'dictating') {
      capture.current?.finish();
      return;
    }
    if (mode !== 'idle') return;
    const browser = window as Window & {
      SpeechRecognition?: new () => Recognition;
      webkitSpeechRecognition?: new () => Recognition;
    };
    const Voice = browser.SpeechRecognition ?? browser.webkitSpeechRecognition;
    if (!Voice) {
      setNotice(t('Dictation unavailable. Hold the microphone to record.', '无法听写，长按麦克风可录音。'));
      return;
    }
    preview.current?.pause();
    setNotice('');
    const recognizer = new Voice();
    recognizer.lang = locale === 'en' ? 'en-US' : 'zh-CN';
    const close = () => {
      if (capture.current !== session) return;
      capture.current = null;
      setMode('idle');
    };
    const session = {
      cancel: () => {
        close();
        recognizer.abort();
      },
      finish: () => recognizer.stop(),
    };
    capture.current = session;
    recognizer.onresult = (e) => {
      if (capture.current !== session) return;
      const words = e.results[0]?.[0]?.transcript.trim();
      if (words) setDraft([draft.trim(), words].filter(Boolean).join(' '));
    };
    recognizer.onend = close;
    recognizer.onerror = () => {
      if (capture.current !== session) return;
      setNotice(
        t(
          'Couldn’t dictate. Check microphone access or try recording.',
          '听写失败，请检查麦克风权限或尝试录音。',
        ),
      );
      close();
    };
    setMode('dictating');
    try {
      recognizer.start();
    } catch {
      recognizer.onerror();
    }
  }

  function clearVoice() {
    preview.current?.pause();
    setAudio(undefined);
    setVoiceState('ready');
    setTranscript('');
  }

  async function record() {
    if (capture.current || !active) return;
    clearVoice();
    setNotice('');
    setMode('requesting');
    let stream: MediaStream | undefined;
    let recorder: MediaRecorder | undefined;
    let context: AudioContext | undefined;
    let interval: number | undefined;
    let limit: number | undefined;
    const release = () => {
      clearInterval(interval);
      clearTimeout(limit);
      if (recorder && recorder.state !== 'inactive') recorder.stop();
      stream?.getTracks().forEach((track) => track.stop());
      if (context && context.state !== 'closed') void context.close();
    };
    const cancel = () => {
      if (capture.current !== session) return;
      capture.current = null;
      release();
      setMode('idle');
    };
    const fail = () => {
      if (capture.current !== session) return;
      cancel();
      setNotice(
        t('Couldn’t record. Check microphone access and try again.', '录音失败，请检查麦克风权限后重试。'),
      );
    };
    const session = {
      cancel,
      finish: () => {
        if (recorder?.state === 'recording') {
          setMode('encoding');
          release();
        }
      },
    };
    capture.current = session;
    try {
      stream = await navigator.mediaDevices.getUserMedia({ audio: { channelCount: 1 } });
      if (capture.current !== session) {
        release();
        return;
      }
      context = new AudioContext();
      // A suspended level meter must never block recording or the 60-second stop.
      void context.resume().catch(() => {});
      const analyser = context.createAnalyser();
      analyser.fftSize = 1024;
      context.createMediaStreamSource(stream).connect(analyser);
      const samples = new Uint8Array(analyser.fftSize);
      const parts: Blob[] = [];
      recorder = new MediaRecorder(stream);
      recorder.ondataavailable = (event) => {
        if (event.data.size) parts.push(event.data);
      };
      recorder.onerror = fail;
      recorder.onstop = async () => {
        if (capture.current !== session) return;
        release();
        setMode('encoding');
        try {
          const wav = await toWave(new Blob(parts, { type: parts[0]?.type }));
          if (capture.current !== session) return;
          capture.current = null;
          setMode('idle');
          setVoiceState('pending');
          setAudio(wav);
        } catch {
          fail();
        }
      };
      recorder.start();
      setMode('recording');
      setMeter({ seconds: 0, levels: [] });
      const started = performance.now();
      interval = window.setInterval(() => {
        analyser.getByteTimeDomainData(samples);
        const peak = samples.reduce((max, n) => Math.max(max, Math.abs(n - 128)), 0);
        const seconds = Math.min(60, Math.floor((performance.now() - started) / 1000));
        setMeter((previous) => ({
          seconds,
          levels: [...previous.levels.slice(-23), Math.min(30, 3 + peak)],
        }));
      }, 90);
      limit = window.setTimeout(session.finish, 60_000);
    } catch {
      fail();
    }
  }

  const unique = new Set<string>();
  const foods = photos
    .flatMap((photo) => (photo.state === 'ready' ? photo.foods : []))
    .filter((food) => {
      const key = (food.normalizedName || food.name).trim().toLowerCase();
      if (!key || unique.has(key)) return false;
      unique.add(key);
      return true;
    });
  const review = photos.find((photo) => photo.state === 'review');
  const message =
    [draft.trim(), transcript.trim()].filter(Boolean).join('\n') ||
    (photos.length ? t('What can I make with these ingredients?', '用这些食材可以做什么？') : '');
  const ready =
    active &&
    mode === 'idle' &&
    message.length > 0 &&
    message.length <= 2000 &&
    photos.every((photo) => photo.state === 'ready') &&
    (!audio || (voiceState === 'ready' && transcript.trim().length > 0));

  function submit() {
    if (busy || !ready) return;
    send(
      message,
      photos.map((photo) => photo.jpeg!),
      audio,
      foods.slice(0, 30),
    );
    setDraft('');
    clearVoice();
    setPhotos([]);
    setNotice('');
  }

  const dictating = mode === 'dictating';
  const micLabel = dictating ? t('Finish dictation', '结束听写') : t('Dictate', '听写');
  const recording = mode !== 'idle' && !dictating;
  return (
    <div
      className="chat-composer"
      data-dragging={dragging}
      onDragOver={(event) => {
        if (event.dataTransfer.types.includes('Files')) {
          event.preventDefault();
          setDragging(true);
        }
      }}
      onDragLeave={(event) => {
        if (!(event.relatedTarget instanceof Node) || !event.currentTarget.contains(event.relatedTarget))
          setDragging(false);
      }}
      onDrop={(event) => {
        event.preventDefault();
        setDragging(false);
        addPhotos(event.dataTransfer.files);
      }}
      onPaste={(event) => {
        if (event.clipboardData.files.length) {
          event.preventDefault();
          addPhotos(event.clipboardData.files);
        }
      }}
      onKeyDown={(event) => {
        if (event.key === 'Escape') capture.current?.cancel();
      }}
    >
      {photos.length > 0 && (
        <>
          <div className="cc-photos">
            {photos.map((photo, index) => (
              <div key={photo.id}>
                {photo.jpeg && <Thumbnail file={photo.jpeg} />}
                <button
                  type="button"
                  className="cc-remove"
                  aria-label={t('Remove photo ', '移除照片 ') + (index + 1)}
                  onClick={() => setPhotos((previous) => previous.filter((p) => p.id !== photo.id))}
                >
                  <X size={16} />
                </button>
                {photo.state === 'pending' && <span>{t('Checking…', '识别中…')}</span>}
                {photo.state === 'failed' && (
                  <button
                    type="button"
                    className="cc-retry"
                    onClick={() => patch(photo.id, { state: 'pending' })}
                  >
                    {t('Retry', '重试')}
                  </button>
                )}
                {photo.state === 'review' && <span>{t('Check', '待确认')}</span>}
              </div>
            ))}
          </div>
          {pending && active && (
            <MediaActivity
              t={t}
              key={pending.id}
              message={
                (pending.jpeg
                  ? t('Identifying ingredients', '正在识别食材')
                  : t('Preparing photo', '正在处理照片')) +
                ' · ' +
                (photos.indexOf(pending) + 1) +
                '/' +
                photos.length
              }
            />
          )}
          {review && (
            <button type="button" className="cc-review" onClick={() => patch(review.id, { state: 'ready' })}>
              {t('Confirm ingredients: ', '确认照片中的食材：')}
              {review.foods.map((item) => item.name).join(locale === 'en' ? ', ' : '、')}
            </button>
          )}
          {photos.some((photo) => photo.state === 'failed') && (
            <p role="status">
              {online
                ? t('Couldn’t identify food. Retry or remove the photo.', '未能识别，请重试或移除照片。')
                : offline}
            </p>
          )}
          {foods.length > 0 && (
            <p className="cc-foods">
              {foods
                .slice(0, 30)
                .map((food) => food.name)
                .join(locale === 'en' ? ', ' : '、')}
            </p>
          )}
          {foods.length > 30 && (
            <p>{t('Only the first 30 ingredients will be sent.', '只发送前 30 种食材。')}</p>
          )}
        </>
      )}
      {recording && (
        <div className="cc-recording">
          <button type="button" onClick={() => capture.current?.cancel()}>
            {t('Cancel', '取消')}
          </button>
          {mode === 'recording' ? (
            <>
              <div className="cc-levels" aria-hidden="true">
                {Array.from({ length: 24 }, (_, i) => (
                  <i key={i} style={{ height: meter.levels[i] || 3 }} />
                ))}
              </div>
              <span>{meter.seconds}/60 s</span>
              <button type="button" onClick={() => capture.current?.finish()}>
                {t('Done', '完成')}
              </button>
            </>
          ) : (
            <span>
              {mode === 'requesting'
                ? t('Starting microphone…', '正在打开麦克风…')
                : t('Preparing audio…', '正在处理录音…')}
            </span>
          )}
        </div>
      )}
      {audio && (
        <>
          <div className="cc-player">
            <audio controls ref={preview} src={voiceUrl} aria-label={t('Recording', '录音')} />
            <button type="button" disabled={dictating} onClick={record}>
              {t('Record again', '重录')}
            </button>
            <button type="button" aria-label={t('Delete recording', '删除录音')} onClick={clearVoice}>
              <Trash size={20} />
            </button>
          </div>
          {voiceState === 'failed' ? (
            <p role="status">
              {online ? t('Couldn’t transcribe.', '语音转写失败。') : offline}{' '}
              <button type="button" onClick={() => setVoiceState('pending')}>
                {t('Retry', '重试')}
              </button>
            </p>
          ) : voiceState === 'pending' ? (
            active && <MediaActivity t={t} message={t('Transcribing…', '转写中…')} />
          ) : (
            <textarea
              rows={2}
              aria-label={t('Transcript', '录音文字')}
              value={transcript}
              onChange={(event) => setTranscript(event.target.value)}
            />
          )}
        </>
      )}
      {dictating && <p role="status">{t('Listening… Tap again to finish.', '正在听… 再点一次结束。')}</p>}
      {message.length > 2000 ? (
        <p role="alert">
          {t('Keep your message under 2,000 characters.', '消息最多 2000 字，请缩短后发送。')}
        </p>
      ) : (
        notice && <p role="status">{notice}</p>
      )}
      <div className="cc-bar">
        <input
          type="file"
          ref={picker}
          multiple
          accept="image/*"
          hidden
          aria-label={t('Attach photos', '添加照片')}
          onChange={(event) => {
            if (event.target.files) addPhotos(event.target.files);
            event.target.value = '';
          }}
        />
        <button
          type="button"
          aria-label={t('Add photos', '选择照片')}
          title={t('Add up to five photos', '最多选择五张照片')}
          disabled={photos.length >= 5 || mode !== 'idle'}
          onClick={() => picker.current?.click()}
        >
          <Plus size={24} />
        </button>
        <textarea
          ref={input}
          rows={1}
          aria-label={t('Ask Murphy', '问问墨菲')}
          placeholder={t('Ask Murphy…', '问问墨菲…')}
          readOnly={dictating}
          value={draft}
          onChange={(event) => setDraft(event.target.value)}
          onKeyDown={(event) => {
            if (
              event.key === 'Enter' &&
              !event.shiftKey &&
              !event.nativeEvent.isComposing &&
              event.nativeEvent.keyCode !== 229
            ) {
              event.preventDefault();
              submit();
            }
          }}
        />
        <button
          type="button"
          className="cc-mic"
          aria-label={micLabel}
          aria-pressed={dictating}
          disabled={recording}
          title={t(
            'Tap to dictate. Hold or press Shift+Enter to record.',
            '轻点听写，长按或按 Shift+Enter 录音。',
          )}
          onContextMenu={(event) => event.preventDefault()}
          onPointerDown={(event) => {
            if (!event.isPrimary || event.button !== 0) return;
            held.current = false;
            if (dictating) return;
            event.currentTarget.setPointerCapture(event.pointerId);
            hold.current = window.setTimeout(() => {
              held.current = true;
              void record();
            }, 450);
          }}
          onPointerUp={() => clearTimeout(hold.current)}
          onPointerCancel={() => clearTimeout(hold.current)}
          onKeyDown={(event) => {
            if (event.shiftKey && event.key === 'Enter') {
              event.preventDefault();
              void record();
            }
          }}
          onClick={(event) => {
            if (!held.current || event.detail === 0) dictate();
          }}
        >
          {dictating ? <Waveform size={23} /> : <Microphone size={23} />}
        </button>
        <button
          type="button"
          className="cc-send"
          aria-label={busy ? t('Stop reply', '停止回复') : t('Send', '发送')}
          disabled={!busy && !ready}
          onClick={busy ? stop : submit}
        >
          {busy ? <Stop weight="fill" size={19} /> : <ArrowUp size={22} />}
        </button>
      </div>
    </div>
  );
}
