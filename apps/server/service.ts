import {
  childProfiles,
  createIngredient,
  normalizeIngredientName,
  type RecipeRecommendation,
  type RecipeDetailRecipeInput,
  type ChildProfile,
  type IngredientItem,
  type RecipeDetail,
} from './data.js';
import {
  generateRecipeDetail,
  generateRecipePlan,
  type GeneratedRecommendationPayload,
} from './mastra/kitchen.js';
import type { GenerationOptions } from './mastra/runtime.js';

export interface RecommendationError {
  code: string;
  message: string;
}

export type RecommendationResult = { data: GeneratedRecommendationPayload } | { error: RecommendationError };

const defaultRecommendationProfile: ChildProfile = {
  id: 'chat_context_profile',
  nickname: '小学阶段学生',
  age: 8,
  tastePreferences: ['低油脂', '轻口味', '膳食均衡', '维生素丰富', '搭配均衡'],
  allergens: [],
  dietaryHabits: ['低油脂', '轻口味', '膳食均衡', '维生素丰富', '搭配均衡'],
};

const pinyinIngredientCandidates: Record<string, string> = {
  xihongshi: '西红柿',
  fanqie: '番茄',
  huanggua: '黄瓜',
  qinggua: '青瓜',
  tudou: '土豆',
  malingshu: '马铃薯',
  huluobo: '胡萝卜',
  bailuobo: '白萝卜',
  hongluobo: '红萝卜',
  nangua: '南瓜',
  donggua: '冬瓜',
  sigua: '丝瓜',
  yumi: '玉米',
  qiezi: '茄子',
  qingcai: '青菜',
  baicai: '白菜',
  shengcai: '生菜',
  bocai: '菠菜',
  xilan: '西兰花',
  xilanhua: '西兰花',
  pingguo: '苹果',
  xiangjiao: '香蕉',
  caomei: '草莓',
  putao: '葡萄',
  chengzi: '橙子',
  juzi: '橘子',
  xigua: '西瓜',
  taozi: '桃子',
  limeng: '柠檬',
  jirou: '鸡肉',
  yarou: '鸭肉',
  erou: '鹅肉',
  zhurou: '猪肉',
  niurou: '牛肉',
  yangrou: '羊肉',
};

function normalizePinyinInput(value: string) {
  return value
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z]/g, '');
}

function expandPinyinIngredientCandidates(value: string) {
  const normalized = normalizePinyinInput(value);
  if (!normalized) {
    return [];
  }

  const keys = Object.keys(pinyinIngredientCandidates).sort((left, right) => right.length - left.length);
  const results: string[] = [];
  let cursor = 0;

  while (cursor < normalized.length) {
    const matchedKey = keys.find((key) => normalized.startsWith(key, cursor));
    if (!matchedKey) {
      cursor += 1;
      continue;
    }

    results.push(pinyinIngredientCandidates[matchedKey]);
    cursor += matchedKey.length;
  }

  return [...new Set(results)];
}

export function parseTextToIngredients(text: string) {
  const parts = text
    .split(/[，,、\s]+/)
    .map((item) => item.trim())
    .filter(Boolean);
  const ingredients: IngredientItem[] = [];
  let pinyinBuffer = '';

  const flushPinyinBuffer = () => {
    if (!pinyinBuffer) {
      return;
    }

    const candidates = expandPinyinIngredientCandidates(pinyinBuffer);
    if (candidates.length > 0) {
      ingredients.push(...candidates.map((name) => createIngredient(name, 'manual')));
    }
    pinyinBuffer = '';
  };

  parts.forEach((part) => {
    const cleanedPart = part.replace(/^(两个|一个|半根|半个|一根|一份)/, '');

    if (/^[a-zA-ZāáǎàēéěèīíǐìōóǒòūúǔùǖǘǚǜüÜ]+$/.test(cleanedPart)) {
      pinyinBuffer += cleanedPart;
      return;
    }

    flushPinyinBuffer();
    ingredients.push(createIngredient(cleanedPart, 'manual'));
  });

  flushPinyinBuffer();
  return ingredients;
}

export function resolveProfile(profileId: string, profileInput?: Partial<ChildProfile> | null) {
  const normalizedProfileId = profileId.trim();
  const matchedProfile = childProfiles.find((item) => item.id === normalizedProfileId);

  if (matchedProfile && !profileInput) {
    return matchedProfile;
  }

  const resolvedProfileId =
    String(profileInput?.id ?? normalizedProfileId).trim() || defaultRecommendationProfile.id;

  return {
    id: resolvedProfileId || defaultRecommendationProfile.id,
    nickname: profileInput?.nickname ? String(profileInput.nickname) : defaultRecommendationProfile.nickname,
    age:
      Number.isFinite(Number(profileInput?.age)) && Number(profileInput?.age) > 0
        ? Number(profileInput?.age)
        : defaultRecommendationProfile.age,
    tastePreferences:
      Array.isArray(profileInput?.tastePreferences) && profileInput.tastePreferences.length > 0
        ? profileInput.tastePreferences
        : defaultRecommendationProfile.tastePreferences,
    allergens: Array.isArray(profileInput?.allergens)
      ? profileInput.allergens
      : defaultRecommendationProfile.allergens,
    dietaryHabits:
      Array.isArray(profileInput?.dietaryHabits) && profileInput.dietaryHabits.length > 0
        ? profileInput.dietaryHabits
        : defaultRecommendationProfile.dietaryHabits,
  } satisfies ChildProfile;
}

function validateRecommendationInput(
  profileId: string,
  ingredients: IngredientItem[],
  profileInput?: Partial<ChildProfile> | null,
): { profile: ChildProfile } | { error: RecommendationError } {
  const profile = resolveProfile(profileId, profileInput);
  if (!profile) {
    return {
      error: { code: 'PROFILE_NOT_FOUND', message: '无法生成默认儿童推荐档案。' },
    };
  }

  if (ingredients.length === 0) {
    return {
      error: { code: 'INVALID_ARGUMENT', message: '至少需要一个食材才能开始推荐。' },
    };
  }

  return { profile };
}

function failed(options?: GenerationOptions) {
  return {
    error: {
      code: 'GENERATION_FAILED',
      message:
        options?.locale === 'en'
          ? 'Could not verify the result. Check ingredients and try again.'
          : '未能验证生成结果，请检查食材后重试。',
    },
  };
}

export async function recommendRecipes(
  profileId: string,
  ingredients: IngredientItem[],
  profileInput?: Partial<ChildProfile> | null,
  userPrompt = '',
  generationOptions: GenerationOptions = {},
): Promise<RecommendationResult> {
  const validation = validateRecommendationInput(profileId, ingredients, profileInput);
  if ('error' in validation) return validation;
  try {
    return { data: await generateRecipePlan(validation.profile, ingredients, userPrompt, generationOptions) };
  } catch {
    return failed(generationOptions);
  }
}

interface DetailInput {
  profileId: string;
  ingredients: IngredientItem[];
  profileInput?: Partial<ChildProfile> | null;
  generationOptions?: GenerationOptions;
}
export async function getRecipeDetailForRecommendation(
  input: DetailInput & { recipe: RecipeDetailRecipeInput | RecipeDetail },
) {
  try {
    const profile = resolveProfile(input.profileId, input.profileInput);
    return {
      data: await generateRecipeDetail(profile, input.ingredients, input.recipe, input.generationOptions),
    };
  } catch {
    return failed(input.generationOptions);
  }
}

export async function getRecipeDetailsForRecommendations(
  input: DetailInput & { recipes: RecipeRecommendation[] },
) {
  if (input.recipes.length > 3) return { error: { code: 'INVALID_ARGUMENT', message: 'Maximum 3 recipes' } };
  const data: RecipeDetail[] = [];
  for (const recipe of input.recipes) {
    const result = await getRecipeDetailForRecommendation({ ...input, recipe });
    if ('error' in result) return result;
    data.push(result.data);
  }
  return { data };
}

const filenameIngredientMap = ['番茄', '鸡蛋', '黄瓜', '玉米', '面条', '土豆', '南瓜', '胡萝卜'];
export function extractIngredientsFromFilename(filename: string) {
  const lowered = filename.toLowerCase();
  const matches = filenameIngredientMap.filter((ingredient) => lowered.includes(ingredient.toLowerCase()));

  if (matches.length > 0) {
    return matches.map((ingredient) => createIngredient(ingredient, 'image'));
  }

  return [createIngredient('番茄', 'image'), createIngredient('鸡蛋', 'image')];
}

export function parseIngredientJson(content: string, source: IngredientItem['source']) {
  const parsed = JSON.parse(content) as {
    ingredients?: Array<{ name?: string; quantity?: string; confidence?: number }>;
  };

  const items = parsed.ingredients ?? [];
  return items
    .filter((item) => item.name)
    .map((item) => ({
      ...createIngredient(item.name!, source, item.quantity ?? ''),
      name: item.name!,
      ...(source === 'image' ? { confidence: item.confidence ?? 0 } : {}),
    }));
}
