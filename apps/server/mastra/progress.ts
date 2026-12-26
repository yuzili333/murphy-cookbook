import type { GenerationStage } from './runtime.js';

// Public milestones only. Provider deltas never cross this boundary.
export type ProgressEvent = {
  type: 'status';
  code: string;
  message: string;
  elapsedMs: number;
};

export function progressReporter(locale: string, send: (event: ProgressEvent) => void) {
  const started = performance.now();
  const report = (code: string, en: string, zh: string) =>
    send({
      type: 'status',
      code,
      message: locale === 'en' ? en : zh,
      elapsedMs: Math.round(performance.now() - started),
    });
  function onProgress(stage: GenerationStage) {
    if (stage === 'retry') report(stage, 'Trying again…', '正在重新尝试…');
    else if (stage === 'preparing_card') report(stage, 'Preparing a recipe card…', '正在整理菜谱卡片…');
    else report(stage, 'Putting the reply together…', '正在整理回复…');
  }
  return { report, onProgress };
}
