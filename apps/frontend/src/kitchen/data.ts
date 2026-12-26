import { useEffect, useState } from 'react';
import catalog from './catalog.json';
import strings from '../../../ios/MurphyCookbook/Resources/zh-Hans.lproj/Localizable.strings?raw';
import type { ChildProfile, RecipeRecommendation } from '../types';

export type Locale = 'en' | 'zh';
export type Step = {
  title: string;
  description: string;
  parentAction?: string;
  image?: string;
  seconds?: number;
  tip?: string;
  requiresParentAssist?: boolean;
  riskLevel?: string;
};
export type Dish = {
  id: string;
  name: string;
  minutes: number;
  servings?: number;
  selectedServings?: number;
  meal?: string;
  avoid: string[];
  verified?: string[];
  ingredients: { name: string; quantity: string }[];
  steps: Step[];
  tools?: string;
  fact?: string;
  protein?: boolean;
  remote?: RecipeRecommendation;
  warnings?: string[];
};
export type Progress = { dish: Dish; index: number; deadline?: number };
export type Translate = (english: string, chinese?: string) => string;
export const dishes: Dish[] = catalog.dishes;
export const { pantry, exclusions } = catalog;
export const meals = [...new Set(dishes.map((d) => d.meal!))];
const stringsMap = new Map(
  [...strings.matchAll(/^("(?:[^"\\]|\\.)*") = ("(?:[^"\\]|\\.)*");/gm)].map(([, key, value]) => [
    JSON.parse(key),
    JSON.parse(value),
  ]),
);
export const translate =
  (locale: Locale): Translate =>
  (text, zh) =>
    locale === 'en' ? text : (zh ?? stringsMap.get(text) ?? text);
const photos = import.meta.glob<string>(
  '../../../ios/MurphyCookbook/Resources/Assets.xcassets/{PhonePhotos,StepPhotos}/*.imageset/*.jpg',
  { eager: true, query: '?url', import: 'default' },
);
const assets = Object.fromEntries(
  Object.entries(photos).map(([path, url]) => [path.split('/').at(-2)!.split('.')[0], url]),
);
export function photo(id: string) {
  return assets[id];
}
export function foodID(name: string) {
  const clean = name.trim().toLowerCase();
  const item = pantry.find((p) => p.name.toLowerCase() === clean || translate('zh')(p.name) === clean);
  if (item) return item.id;
  if (clean.includes('sweet potato')) return 'sweetPotato';
  if (clean.includes('yogurt')) return 'plainYogurt';
  const words = clean.replace(/ies\b/g, 'y').split(/[^a-z]+/);
  return pantry.find((p) => words.some((w) => [p.id, p.id + 's', p.id + 'es'].includes(w)))?.id;
}
const dishPhotos = new Map<string, string>();
const chinese = translate('zh');
for (const dish of dishes) {
  for (const title of [dish.name, chinese(dish.name)]) {
    dishPhotos.set(title.trim().toLowerCase(), photo(dish.id));
  }
}
export function dishPhoto(d: Dish) {
  for (const title of [d.name, d.remote?.englishName, d.remote?.name]) {
    const match = title && dishPhotos.get(title.trim().toLowerCase());
    if (match) return match;
  }
  return import.meta.env.BASE_URL + 'brand/plate.svg';
}
export function allowed(d: Dish, avoid: string[]) {
  return d.remote
    ? avoid.every((a) => d.verified?.includes(a)) &&
        !d.remote.extraIngredients?.length &&
        d.ingredients.length > 0
    : !avoid.some((a) => d.avoid.includes(a));
}
export function profile(allergens: string[]): ChildProfile {
  return { id: 'kitchen', nickname: 'Cook', age: 8, dietaryHabits: [], tastePreferences: [], allergens };
}
export function stepInstructions(step: Step, t: Translate) {
  const parent = step.parentAction?.trim();
  const text = step.description.trim();
  const assisted =
    parent ||
    step.requiresParentAssist ||
    (step.riskLevel && !['low', 'none'].includes(step.riskLevel.toLowerCase())) ||
    /\b(knife|oven|heat|boil|stove|chop|slice|blend|microwave|grate|peel|fry|hot|simmer|grill|steam|bake|toaster|sharp|flame)\b|刀|切|烤|火|热|蒸|煮|锅|炸|炒|搅拌机/i.test(
      [step.title, text, step.tip].join(' '),
    );
  const generic = [
    'Grown-up task',
    '大人操作',
    'Stand back and let a grown-up do this step.',
    '请退后，让大人完成这一步。',
  ];
  const shared = !assisted || (parent && parent !== text && !generic.includes(text));
  return {
    instruction: shared ? t(text) : '',
    adult: assisted ? t('Grown-up · ', '大人操作 · ') + t(parent || text) : '',
  };
}
export function useStored<T>(key: string, fallback: T) {
  const [value, set] = useState<T>(() => {
    try {
      return JSON.parse(localStorage.getItem(key) ?? 'null') ?? fallback;
    } catch {
      return fallback;
    }
  });
  useEffect(() => {
    try {
      localStorage.setItem(key, JSON.stringify(value));
    } catch {
      window.dispatchEvent(new Event('storage-full'));
    }
  }, [key, value]);
  return [value, set] as const;
}
export function remember(list: Dish[], dish: Dish) {
  return [dish, ...list.filter((d) => d.id !== dish.id)].slice(0, 60);
}
export const itemFor = (name: string, index: number) => ({
  id: 'item-' + index,
  name,
  quantity: '',
  source: 'manual' as const,
});
