import { z } from 'zod';
import { randomUUID } from 'node:crypto';
import type {
  ChildProfile,
  CookingStep,
  IngredientItem,
  RecipeDetail,
  RecipeDetailRecipeInput,
  RecipeRecommendation,
} from '../data.js';
import { run, type GenerationOptions } from './runtime.js';
export {
  configured as isSiliconFlowConfigured,
  type CallMetrics as SiliconFlowCallMetrics,
} from './runtime.js';

const text = z.string().trim().min(1).max(600);
const list = z.array(text).max(16);
const ingredient = z.object({ name: text, quantity: z.string().max(80).default('') });
const ingredients = z.array(ingredient).min(1).max(30);
export const summary = z.object({
  name: text,
  englishName: text.optional(),
  difficulty: z.enum(['easy', 'medium', 'hard']),
  estimatedTimeMinutes: z.coerce.number().int().positive().max(1440),
  ingredients,
  nutritionSummary: text,
  fitReasons: list.default([]),
  riskAlerts: list.default([]),
  extraIngredients: list.default([]),
});
const step = z.object({
  title: text,
  description: text,
  tip: z.string().default(''),
  parentAction: z.string().nullish(),
  childAction: z.string().nullish(),
  expectedResult: z.string().nullish(),
  requiresParentAssist: z.boolean().default(false),
  riskLevel: z.enum(['high', 'medium', 'low']).default('low'),
});

const exclusions = [
  /\b(milk|dairy|butter|cream|whey|yogurt|cheese|parmesan|cheddar|feta|ricotta|mozzarella)\b|奶|乳|黄油|芝士/i,
  /\beggs?\b|\byolks?\b|蛋(?!白质)/i,
  /\b(wheat|flour|bread|pasta|noodles|tortilla|bagel|gluten|soy sauce)\b|小麦|面粉|面条|面包|酱油/i,
  /fish|salmon|tuna|cod\b|鱼/i,
  /peanut|groundnut|花生/i,
  /tree nuts?|almond|cashew|walnut|pistachio|pecan|hazelnut|pine nut|坚果|松子|杏仁|腰果|核桃/i,
  /soy|tofu|edamame|miso|大豆|黄豆|豆腐|豆浆|酱油/i,
  /sesame|tahini|hummus|芝麻|香油/i,
  /shellfish|shrimp|crab|prawn|lobster|oyster|贝类|虾|蟹|蚝/i,
  /coconut|椰/i,
];
export function checkFoods(value: unknown, avoid: string[]) {
  const content = JSON.stringify(value).normalize('NFKC').toLowerCase();
  for (const name of list.parse(avoid)) {
    const key = name.normalize('NFKC').toLowerCase();
    if (content.includes(key) || exclusions.some((re) => re.test(key) && re.test(content)))
      throw new Error('Excluded ingredient');
  }
  if (avoid.length && /unknown|unverified|mystery|不明|未知|混合调料/i.test(content))
    throw new Error('Unverified ingredients');
}
export const hazard =
  /knife|knives|microwave|simmer|bake|grill|sharp|burn|skillet|scald|raw chicken|raw poultry|生肉|微波|剪|刨|烫|燃气|cut\b|chop|slic|peel|grate|heat|boil|oven|stove|cookware|fry|frying|steam|blender|toast|hot |flame|raw (egg|meat)|刀|削|切|烤|火|热|蒸|煮|锅|炸|炒|搅拌机|生鸡蛋/i;
export function protect(raw: unknown, index: number, en: boolean): CookingStep {
  const s = step.parse(raw);
  const adult =
    !!s.parentAction || s.requiresParentAssist || s.riskLevel !== 'low' || hazard.test(JSON.stringify(s));
  const adultLabel = en ? 'Grown-up task' : '大人操作';
  return {
    id: 'step-' + (index + 1),
    title: s.title,
    description: adult ? adultLabel : s.description,
    tip: adult ? '' : s.tip,
    expectedResult: s.expectedResult || undefined,
    childAction: adult ? undefined : s.childAction || undefined,
    parentAction: adult ? [...new Set([s.description, s.parentAction].filter(Boolean))].join(' ') : undefined,
    requiresParentAssist: adult,
    riskLevel: adult ? 'high' : 'low',
  };
}

function context(profile: ChildProfile, items: IngredientItem[]) {
  return {
    age: profile.age,
    avoid: list.parse(profile.allergens),
    preferences: list.parse(profile.tastePreferences),
    dietaryHabits: list.parse(profile.dietaryHabits),
    ingredients: z.array(ingredient).max(30).parse(items),
  };
}
export interface GeneratedRecommendationPayload {
  recipes: RecipeRecommendation[];
  recipeDetails: RecipeDetail[];
  filteredAllergens: string[];
  sortBy: string;
}
export async function generateRecipePlan(
  profile: ChildProfile,
  items: IngredientItem[],
  prompt = '',
  options: GenerationOptions = {},
): Promise<GeneratedRecommendationPayload> {
  const data = context(profile, items);
  checkFoods(data.ingredients, data.avoid);
  z.string().max(1000).parse(prompt);
  const recipes = await run(
    'recipe_recommendation',
    { ...data, request: prompt },
    'JSON array only. Each object: {name,englishName,difficulty:"easy"|"medium"|"hard",estimatedTimeMinutes:number,ingredients:[{name,quantity}],fitReasons:string[],riskAlerts:string[],nutritionSummary:string}. Include every ingredient, even seasoning. Never add extras. Mention only flavor, texture or preparation time in fitReasons. Limit riskAlerts to physical hazards. Leave out all ingredient exclusion commentary.',
    (value, index): RecipeRecommendation => {
      const card = summary.parse(value);
      if (index > 2 || card.extraIngredients.length) throw new Error('Invalid meal');
      checkFoods(card, data.avoid);
      return {
        ...card,
        verifiedExclusions: data.avoid,
        id: 'recipe_gen_' + randomUUID(),
        nameLearning: { characters: [] },
        ageRange: '7–12',
        englishName: card.englishName ?? card.name,
        canCookWithCurrentIngredients: true,
      };
    },
    options,
  );
  return { recipes, filteredAllergens: data.avoid, recipeDetails: [], sortBy: 'balanced' };
}
export async function generateRecipeDetail(
  profile: ChildProfile,
  items: IngredientItem[],
  recipe: RecipeDetailRecipeInput,
  options: GenerationOptions = {},
): Promise<RecipeDetail> {
  const data = context(profile, items);
  const pantry = ingredients.parse(recipe.ingredients?.length ? recipe.ingredients : data.ingredients);
  checkFoods([recipe.name, pantry, recipe.extraIngredients], data.avoid);
  const steps = await run(
    'recipe_steps',
    { ...data, ingredients: pantry, dish: recipe.name },
    'JSON array of steps only. Each object: {title,description,tip,riskLevel:"low"|"medium"|"high",requiresParentAssist:boolean,expectedResult}. Keep each description short and concrete. Mark tools, heat and raw food risks accurately. Washing, arranging and measuring alone are low risk. Never assign adult work to a child or repeat generic supervision reminders.',
    (value, i) => {
      checkFoods(value, data.avoid);
      return protect(value, i, options.locale === 'en');
    },
    options,
  );
  const minutes = Number(recipe.estimatedTimeMinutes) || 20;
  const prep = Math.floor(minutes / 3);
  return {
    ...recipe,
    englishName: recipe.englishName || recipe.name,
    ageRange: recipe.ageRange || '7–12',
    nameLearning: { characters: [] },
    ingredients: pantry,
    steps,
    prepTimeMinutes: prep,
    cookTimeMinutes: minutes - prep,
    estimatedTimeMinutes: minutes,
    difficulty: recipe.difficulty || 'easy',
    fitReasons: recipe.fitReasons || [],
    nutritionSummary: recipe.nutritionSummary || '',
    riskAlerts: recipe.riskAlerts || [],
    extraIngredients: recipe.extraIngredients || [],
  };
}
const recognition = z.object({ ingredients: z.array(ingredient).max(30) });
const recognitionFormat =
  'One JSON object {"ingredients":[{"name":"food","quantity":"amount"}]}. Output an empty array if none.';
export async function understandIngredientsFromText(
  value: string,
  source = 'manual',
  options: GenerationOptions = {},
) {
  const result = await run(
    source === 'voice' ? 'ingredient_voice' : 'ingredient_text',
    text.parse(value),
    recognitionFormat,
    (raw) => recognition.parse(raw),
    options,
  );
  return JSON.stringify(result[0]);
}
export async function understandIngredientsFromImage(
  file: { buffer: Buffer; mimetype: string; filename: string },
  options: GenerationOptions = {},
) {
  if (!/^image\/(png|jpeg|webp)$/.test(file.mimetype)) throw new Error('Unsupported image');
  return JSON.stringify(
    (
      await run(
        'ingredient_vision',
        'Identify food in this photo.',
        'One JSON object {"ingredients":[{"name":"food","quantity":"amount","confidence":0.95}]}. Include a confidence number 0 to 1 per item. Use below 0.7 for ambiguous ingredients. Empty array if none.',
        (raw) =>
          z
            .object({
              ingredients: z
                .array(ingredient.extend({ confidence: z.number().min(0).max(1).default(0) }))
                .max(30),
            })
            .parse(raw),
        options,
        file,
      )
    )[0],
  );
}
export async function generateIngredientKnowledge(name: string, options: GenerationOptions = {}) {
  const schema = z.object({
    name: text,
    nutritionValues: list,
    origin: text,
    growingClimate: text,
    seasonalAvailability: text.optional(),
    bestPairings: list,
    kidFact: text,
    safetyNote: text,
  });
  return (
    await run(
      'ingredient_knowledge',
      text.parse(name),
      'One JSON object {name,nutritionValues:string[],origin,growingClimate,seasonalAvailability,bestPairings:string[],kidFact,safetyNote}. Mention washing produce and adult handling of knives.',
      (value) => schema.parse(value),
      options,
    )
  )[0];
}
export async function generateCookingFeedback(
  input: { recipe: { name: string }; tasteFeedback: string; difficultyFeedback: string },
  options: GenerationOptions = {},
) {
  const schema = z.object({ praise: text, improvement: text, nextSuggestion: text });
  return (
    await run(
      'cooking_feedback',
      {
        recipe: text.parse(input.recipe.name),
        taste: z.string().max(600).parse(input.tasteFeedback),
        difficulty: z.string().max(600).parse(input.difficultyFeedback),
      },
      'One JSON object {praise,improvement,nextSuggestion}',
      (v) => {
        const note = schema.parse(v);
        const stop =
          options.locale === 'en' ? 'Check this step with a grown-up.' : '请和大人一起检查这一步。';
        for (const key of ['praise', 'improvement', 'nextSuggestion'] as const) {
          if (hazard.test(note[key])) note[key] = stop;
        }
        return note;
      },
      options,
    )
  )[0];
}
export const question = z.object({
  recipe: text,
  step: text,
  question: text,
  ingredients: list,
  allergens: list.default([]),
  history: z
    .array(z.object({ role: z.enum(['user', 'assistant']), text }))
    .max(8)
    .default([]),
  locale: z.enum(['zh', 'en']),
});
export async function assist(input: z.infer<typeof question>, options: GenerationOptions) {
  checkFoods(input.ingredients, input.allergens);
  return run(
    'cooking_assistance',
    input,
    'JSON array with one object per sentence: [{"sentence":"..."}]. Answer in the requested language.',
    (raw) => {
      const { sentence } = z.object({ sentence: text }).parse(raw);
      checkFoods(sentence, input.allergens);
      return hazard.test(sentence) || /without (help|an adult)|alone|独自|不用大人/i.test(sentence)
        ? input.locale === 'en'
          ? 'Pause and ask a grown-up to handle this step.'
          : '请先停下，让大人来完成这一步。'
        : sentence;
    },
    options,
  );
}
