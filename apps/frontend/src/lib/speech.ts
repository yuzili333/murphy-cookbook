import { requestSpeech } from './api';
import type { RecipeRecommendation } from '../types';

const toneMarks: Record<string, string[]> = {
  a: ['ā', 'á', 'ǎ', 'à'],
  e: ['ē', 'é', 'ě', 'è'],
  i: ['ī', 'í', 'ǐ', 'ì'],
  o: ['ō', 'ó', 'ǒ', 'ò'],
  u: ['ū', 'ú', 'ǔ', 'ù'],
  v: ['ǖ', 'ǘ', 'ǚ', 'ǜ'],
  ü: ['ǖ', 'ǘ', 'ǚ', 'ǜ'],
};

function applyToneMark(syllable: string, tone: number) {
  if (tone < 1 || tone > 4) {
    return syllable.replace('v', 'ü');
  }

  const normalized = syllable.replace('u:', 'ü');
  const lower = normalized.toLowerCase();
  const priorityIndex =
    lower.indexOf('a') >= 0
      ? lower.indexOf('a')
      : lower.indexOf('e') >= 0
        ? lower.indexOf('e')
        : lower.includes('ou')
          ? lower.indexOf('o')
          : Math.max(lower.lastIndexOf('i'), lower.lastIndexOf('o'), lower.lastIndexOf('u'), lower.lastIndexOf('v'), lower.lastIndexOf('ü'));

  if (priorityIndex < 0) {
    return normalized;
  }

  const vowel = lower[priorityIndex];
  const marked = toneMarks[vowel]?.[tone - 1];
  if (!marked) {
    return normalized;
  }

  return `${normalized.slice(0, priorityIndex)}${marked}${normalized.slice(priorityIndex + 1)}`;
}

export function formatPinyin(pinyin: string) {
  return pinyin
    .split(/\s+/)
    .filter(Boolean)
    .map((syllable) => {
      const match = syllable.match(/^([a-züv:]+)([1-5])$/i);
      if (!match) {
        return syllable;
      }

      return applyToneMark(match[1], Number(match[2]));
    })
    .join(' ');
}

let playback: AbortController | undefined;

export function speak(text: string, lang: string) {
  stopSpeaking();
  if (!text.trim()) return;
  const controller = new AbortController();
  playback = controller;
  const { signal } = controller;
  const timeout = window.setTimeout(() => controller.abort('timeout'), 12000);
  const fallback = () => {
    if (playback !== controller) return;
    stopSpeaking();
    if (!('speechSynthesis' in window)) return;
    const utterance = new SpeechSynthesisUtterance(text);
    utterance.lang = lang;
    utterance.rate = 0.85;
    window.speechSynthesis.speak(utterance);
  };

  void requestSpeech(text, lang.startsWith('zh') ? 'zh' : 'en', signal)
    .finally(() => window.clearTimeout(timeout))
    .then(async (blob) => {
      if (signal.aborted) return;
      const audio = new Audio();
      const url = URL.createObjectURL(blob);
      signal.addEventListener('abort', () => {
        audio.onerror = audio.onended = null;
        audio.pause();
        URL.revokeObjectURL(url);
      }, { once: true });
      audio.onended = stopSpeaking;
      audio.onerror = fallback;
      audio.src = url;
      await audio.play();
    })
    .catch(fallback);
}

export function stopSpeaking() {
  playback?.abort();
  playback = undefined;
  window.speechSynthesis?.cancel();
}

export function buildCharacterSpeech(character: RecipeRecommendation['nameLearning']['characters'][number]) {
  return `${character.character}，拼音 ${formatPinyin(character.pinyin)}，${character.strokes} 画，${character.structure}。${character.hint}`;
}
