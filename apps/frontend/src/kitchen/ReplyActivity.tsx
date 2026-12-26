import { useEffect, useState } from 'react';
import { CaretDown, CheckCircle, Waveform } from '@phosphor-icons/react';
import type { StreamEvent } from '../types';
import type { Translate } from './data';

type Status = Extract<StreamEvent, { type: 'status' }>;
export type Activity = {
  started: number;
  stages: { code?: string; message: string; ms: number }[];
  duration?: number;
};
export function startActivity(message: string): Activity {
  return { started: Date.now(), stages: [{ message, ms: 0 }] };
}
export function advance(activity: Activity, event: Status): Activity {
  const last = activity.stages.at(-1);
  if (
    activity.duration != null ||
    activity.stages.length >= 32 ||
    !event.message ||
    (last?.message === event.message && last.code === event.code)
  )
    return activity;
  const next = {
    code: event.code,
    message: event.message.slice(0, 180),
    ms: Math.max(0, Date.now() - activity.started),
  };
  return { ...activity, stages: [...activity.stages, next] };
}
function useElapsed(started?: number) {
  const [now, setNow] = useState(Date.now);
  useEffect(() => {
    if (started == null) return;
    const timer = window.setInterval(() => setNow(Date.now()), 1000);
    return () => window.clearInterval(timer);
  }, [started]);
  return started == null ? 0 : Math.max(0, Math.floor((now - started) / 1000));
}

export function MediaActivity({ message, t }: { message: string; t: Translate }) {
  const [started] = useState(Date.now);
  const seconds = useElapsed(started);
  return (
    <p role="status">
      {message}
      {seconds >= 8 && t(` · ${seconds}s`, ` · ${seconds} 秒`)}
      {seconds >= 20 && t(' · Still waiting…', ' · 仍在等待结果…')}
    </p>
  );
}

export function ReplyActivity({
  activity,
  t,
  offline,
}: {
  activity: Activity;
  t: Translate;
  offline?: () => void;
}) {
  const [expanded, setExpanded] = useState(false);
  const done = activity.duration != null;
  const seconds = useElapsed(done ? undefined : activity.started);
  const last = activity.stages.at(-1)!;
  const elapsed = ((activity.duration ?? 0) / 1000).toFixed(1);
  const label = done
    ? t(`Completed in ${elapsed}s`, `已完成 · 用时 ${elapsed} 秒`)
    : last.code === 'reply'
      ? t('Still replying…', '正在继续回复…')
      : last.message;
  useEffect(() => {
    if (done) setExpanded(false);
  }, [done]);
  return (
    <div className="reply-activity">
      <button type="button" aria-expanded={expanded} onClick={() => setExpanded((v) => !v)}>
        {done ? <CheckCircle weight="fill" /> : <Waveform className="thinking" weight="bold" />}
        <span role="status">{label}</span>
        {seconds >= 8 && <small>{t(`${seconds}s`, `${seconds} 秒`)}</small>}
        <CaretDown size={13} />
      </button>
      {seconds >= 20 && (
        <div className="reply-wait">
          {t('This is taking a little longer.', '这次需要多等一会儿。')}
          {offline && <button onClick={offline}>{t('Use offline recipes', '改用离线食谱')}</button>}
        </div>
      )}
      {expanded && (
        <ol>
          {activity.stages.map((stage, index) => (
            <li key={index}>
              <CheckCircle weight="fill" />
              <span>{stage.message}</span>
              <small>
                {(stage.ms / 1000).toFixed(1)}
                {t('s', ' 秒')}
              </small>
            </li>
          ))}
        </ol>
      )}
    </div>
  );
}
