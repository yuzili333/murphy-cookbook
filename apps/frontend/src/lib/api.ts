import type {
  ChildProfile,
  IngredientKnowledge,
  IngredientItem,
  ImageRecognitionResponse,
  RecipeDetail,
  RecipeCookingVideo,
  RecipeVideoConfigInput,
  RecipeVideoConfigListResult,
  RecipeRecommendation,
  SeasonalIngredientSuggestion,
  StreamEvent,
} from '../types';
import { parseSseChunk } from './streamAst';

function resolveDefaultApiBase() {
  return '/api/v1';
}

function normalizeApiBase(base: string) {
  return base.endsWith('/') ? base.slice(0, -1) : base;
}

const API_BASE = normalizeApiBase(
  import.meta.env.PROD
    ? import.meta.env.BASE_URL + 'api/v1'
    : import.meta.env.VITE_API_BASE_URL || resolveDefaultApiBase(),
);

function setDevice(headers: Headers) {
  try {
    const id = localStorage.getItem('murphy.device') || crypto.randomUUID();
    localStorage.setItem('murphy.device', id);
    headers.set('X-Murphy-Device', id);
  } catch {
    /* IP limits still apply without local storage. */
  }
}

export async function requestSpeech(text: string, locale: 'zh' | 'en', signal: AbortSignal) {
  const headers = new Headers({ 'Content-Type': 'application/json' });
  setDevice(headers);
  const response = await fetch(`${API_BASE}/chat/speech`, {
    method: 'POST',
    headers,
    body: JSON.stringify({ text, locale }),
    signal,
  });
  if (!response.ok || response.headers.get('Content-Type')?.split(';')[0] !== 'audio/mpeg') {
    throw new Error('Speech unavailable');
  }
  return response.blob();
}

export interface GenerationLocaleOptions {
  locale?: 'zh' | 'en';
  pinyinMode?: boolean;
  signal?: AbortSignal;
}

interface ApiEnvelope<T> {
  data: T;
}

export class ApiError extends Error {
  status: number;
  code?: string;

  constructor(message: string, status: number, code?: string) {
    super(message);
    this.name = 'ApiError';
    this.status = status;
    this.code = code;
  }
}

function getCurrentLocale() {
  try {
    return window.localStorage.getItem('murphy-cookbook.locale.v1') === 'en' ? 'en' : 'zh';
  } catch {
    return 'zh';
  }
}

function localizeApiErrorMessage(message: string) {
  if (getCurrentLocale() !== 'en') {
    return message;
  }

  if (!message) {
    return 'Request failed. Please try again later.';
  }

  const exactTranslations: Record<string, string> = {
    '请求失败，请稍后再试。': 'Request failed. Please try again later.',
    '请求失败，请稍后尝试。': 'Request failed. Please try again later.',
    '流式消息解析失败。': 'Failed to parse the streaming response.',
    '菜谱推荐模型返回内容无法解析为有效JSON。': 'The recipe recommendation response could not be parsed.',
    菜谱推荐模型返回内容无法解析为有效JSON: 'The recipe recommendation response could not be parsed.',
    '菜谱步骤模型返回内容无法解析为有效JSON。': 'The cooking steps response could not be parsed.',
    菜谱步骤模型返回内容无法解析为有效JSON: 'The cooking steps response could not be parsed.',
    接口数据响应超时: 'Request timed out.',
    '接口超时，稍后重试。': 'Request timed out. Please try again later.',
    '推荐失败，请稍后重试。': 'Recipe recommendation failed. Please try again later.',
    '菜谱推荐生成失败。': 'Recipe generation failed.',
    '菜谱详情生成失败。': 'Cooking steps generation failed.',
    '菜谱步骤获取失败。': 'Failed to get cooking steps.',
    '文本理解失败。': 'Failed to understand the text.',
    '图片识别失败。': 'Image recognition failed.',
    '图片上传失败。': 'Image upload failed.',
    '食材知识获取失败。': 'Failed to get ingredient notes.',
    '食材识别失败。': 'Ingredient recognition failed.',
    '食材识别失败，请稍后再试。': 'Ingredient recognition failed. Please try again later.',
    '语音文本解析失败。': 'Voice text parsing failed.',
    '语音文本理解失败。': 'Failed to understand the voice input.',
    '管理员账号或密码错误。': 'The admin username or password is incorrect.',
    '视频配置读取失败。': 'Failed to load recipe video configuration.',
    '视频配置提交失败。': 'Failed to save recipe video configuration.',
    '视频配置更新失败。': 'Failed to update recipe video configuration.',
    '视频配置删除失败。': 'Failed to delete recipe video configuration.',
  };
  const normalized = message.replace(/\s+/g, '').replace(/JSON/g, 'JSON');
  if (exactTranslations[message]) {
    return exactTranslations[message];
  }
  if (exactTranslations[normalized]) {
    return exactTranslations[normalized];
  }
  if (message.includes('菜谱推荐模型返回内容无法解析')) {
    return 'The recipe recommendation response could not be parsed. Please try again.';
  }
  if (message.includes('菜谱步骤模型返回内容无法解析')) {
    return 'The cooking steps response could not be parsed. Please try again.';
  }
  if (message.includes('未返回') || message.includes('无效')) {
    return 'The response did not include valid data. Please try again.';
  }
  if (/[\u4e00-\u9fa5]/.test(message)) {
    return 'Request failed. Please try again later.';
  }

  return message;
}

async function request<T>(path: string, init?: RequestInit): Promise<T> {
  const isFormData = init?.body instanceof FormData;
  const headers = new Headers(init?.headers ?? {});
  setDevice(headers);

  if (!isFormData && !headers.has('Content-Type')) {
    headers.set('Content-Type', 'application/json');
  }

  const response = await fetch(`${API_BASE}${path}`, {
    ...init,
    headers,
  });

  if (!response.ok) {
    let message =
      getCurrentLocale() === 'en' ? 'Request failed. Please try again later.' : '请求失败，请稍后再试。';
    let code: string | undefined;

    try {
      const payload = (await response.json()) as { error?: { code?: string; message?: string } };
      code = payload.error?.code;
      message = localizeApiErrorMessage(payload.error?.message ?? message);
    } catch {
      // Ignore JSON parse errors and keep default message.
    }

    throw new ApiError(localizeApiErrorMessage(message), response.status, code);
  }

  const payload = (await response.json()) as ApiEnvelope<T>;
  return payload.data;
}

async function streamRequest(path: string, init: RequestInit, onEvent: (event: StreamEvent) => void) {
  const headers = new Headers(init.headers ?? {});
  setDevice(headers);
  if (!(init.body instanceof FormData) && !headers.has('Content-Type')) {
    headers.set('Content-Type', 'application/json');
  }

  const response = await fetch(`${API_BASE}${path}`, {
    ...init,
    headers,
  });

  if (!response.ok || !response.body) {
    let message =
      getCurrentLocale() === 'en' ? 'Request failed. Please try again later.' : '请求失败，请稍后再试。';
    try {
      const payload = (await response.json()) as { error?: { message?: string } };
      message = localizeApiErrorMessage(payload.error?.message ?? message);
    } catch {
      // Keep default message.
    }
    throw new Error(localizeApiErrorMessage(message));
  }

  const reader = response.body.getReader();
  const decoder = new TextDecoder();
  let buffer = '';

  while (true) {
    const { done, value } = await reader.read();
    if (done) {
      break;
    }

    buffer += decoder.decode(value, { stream: true });
    const parsed = parseSseChunk(buffer);
    buffer = parsed.rest;
    for (const event of parsed.events) {
      onEvent(event);
    }
  }
}

export function parseIngredientText(text: string, locale = 'en', voice = false, signal?: AbortSignal) {
  const normalizedText = text.trim();

  return request<{ ingredients: IngredientItem[] }>(
    voice ? '/ingredients/parse-voice' : '/ingredients/parse-text',
    {
      method: 'POST',
      signal,
      body: JSON.stringify({ [voice ? 'transcript' : 'text']: normalizedText, locale }),
    },
  );
}

export function uploadIngredientImage(file: File, locale = 'en', signal?: AbortSignal) {
  const form = new FormData();
  form.append('image', file);
  form.append('locale', locale);

  return request<ImageRecognitionResponse>('/ingredients/recognize-image', {
    method: 'POST',
    body: form,
    signal,
  });
}

export function fetchSeasonalIngredientSuggestions(month: number, childContext: string) {
  return request<{ suggestions: SeasonalIngredientSuggestion[] }>('/ingredients/seasonal-suggestions', {
    method: 'POST',
    body: JSON.stringify({
      month,
      childContext: childContext.trim().slice(0, 120),
    }),
  });
}

export function fetchIngredientKnowledge(name: string, options: GenerationLocaleOptions = {}) {
  return request<IngredientKnowledge>('/ingredients/knowledge', {
    method: 'POST',
    body: JSON.stringify({
      name: name.trim().slice(0, 30),
      locale: options.locale ?? 'zh',
      pinyinMode: options.pinyinMode ?? true,
    }),
  });
}

export function streamRecommendations(
  profile: ChildProfile,
  ingredients: IngredientItem[],
  userPrompt: string,
  options: GenerationLocaleOptions,
  onEvent: (event: StreamEvent) => void,
) {
  const normalizedIngredients = ingredients.map((ingredient) => ({
    id: ingredient.id,
    name: ingredient.name,
    normalizedName: ingredient.normalizedName ?? ingredient.name,
    quantity: ingredient.quantity,
    source: ingredient.source,
  }));

  return streamRequest(
    '/recommendations/recipes/stream',
    {
      method: 'POST',
      signal: options.signal,
      body: JSON.stringify({
        profileId: profile.id,
        profile,
        userPrompt,
        locale: options.locale ?? 'zh',
        pinyinMode: options.pinyinMode ?? true,
        ingredients: normalizedIngredients,
        sortBy: 'balanced',
        allowExtraIngredients: false,
      }),
    },
    onEvent,
  );
}

export function streamGeneratedRecipeDetail(
  payload: {
    profileId: string;
    profile: ChildProfile;
    ingredients: IngredientItem[];
    recipe: RecipeDetail | RecipeRecommendation;
    locale?: 'zh' | 'en';
    pinyinMode?: boolean;
    signal?: AbortSignal;
  },
  onEvent: (event: StreamEvent) => void,
) {
  const recipe = payload.recipe;
  return streamRequest(
    '/recipes/detail/stream',
    {
      method: 'POST',
      signal: payload.signal,
      body: JSON.stringify({
        profileId: payload.profileId,
        profile: payload.profile,
        locale: payload.locale ?? 'zh',
        pinyinMode: payload.pinyinMode ?? true,
        ingredients: payload.ingredients.map((ingredient) => ({
          name: ingredient.name,
          normalizedName: ingredient.normalizedName ?? ingredient.name,
          quantity: ingredient.quantity,
          source: ingredient.source,
        })),
        recipe: {
          id: recipe.id,
          name: recipe.name,
          namePinyin: recipe.namePinyin,
          englishName: recipe.englishName,
          ingredients: recipe.ingredients,
          ageRange: recipe.ageRange,
          difficulty: recipe.difficulty,
          estimatedTimeMinutes: recipe.estimatedTimeMinutes,
          fitReasons: recipe.fitReasons,
          riskAlerts: recipe.riskAlerts,
          nutritionSummary: recipe.nutritionSummary,
          extraIngredients: recipe.extraIngredients,
          canCookWithCurrentIngredients: recipe.canCookWithCurrentIngredients,
        },
      }),
    },
    onEvent,
  );
}

export function loginVideoConfig(payload: { username: string; password: string }) {
  return request<{ token: string; user: { username: string; permissions: string[] } }>('/video-config/auth', {
    method: 'POST',
    body: JSON.stringify(payload),
  });
}

export function fetchRecipeVideoConfigs(params: {
  token: string;
  page: number;
  pageSize: number;
  keyword?: string;
  resolution?: '' | '720p' | '1080p';
  sortBy?: 'recipeName' | 'durationSeconds' | 'updatedAt';
  sortOrder?: 'asc' | 'desc';
}) {
  const search = new URLSearchParams();
  search.set('page', String(params.page));
  search.set('pageSize', String(params.pageSize));
  if (params.keyword) search.set('keyword', params.keyword);
  if (params.resolution) search.set('resolution', params.resolution);
  if (params.sortBy) search.set('sortBy', params.sortBy);
  if (params.sortOrder) search.set('sortOrder', params.sortOrder);

  return request<RecipeVideoConfigListResult>(`/video-config/recipes?${search.toString()}`, {
    headers: { Authorization: `Bearer ${params.token}` },
  });
}

export function createRecipeVideoConfig(token: string, payload: RecipeVideoConfigInput) {
  return request<RecipeCookingVideo>('/video-config/recipes', {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}` },
    body: JSON.stringify(payload),
  });
}

export function updateRecipeVideoConfig(token: string, id: string, payload: RecipeVideoConfigInput) {
  return request<RecipeCookingVideo>(`/video-config/recipes/${id}`, {
    method: 'PUT',
    headers: { Authorization: `Bearer ${token}` },
    body: JSON.stringify(payload),
  });
}

export function deleteRecipeVideoConfig(token: string, id: string) {
  return request<{ ok: boolean }>(`/video-config/recipes/${id}`, {
    method: 'DELETE',
    headers: { Authorization: `Bearer ${token}` },
  });
}

export function matchRecipeVideo(recipeName: string) {
  return request<{ video: RecipeCookingVideo | null }>('/recipe-videos/match', {
    method: 'POST',
    body: JSON.stringify({ recipeName }),
  });
}

export function askStep(
  input: {
    recipe: string;
    step: string;
    question: string;
    history: { role: string; text: string }[];
    ingredients: string[];
    allergens: string[];
    locale: string;
  },
  signal: AbortSignal,
  onText: (delta: string) => void,
  onStatus?: (event: Extract<StreamEvent, {type:'status'}>) => void,
) {
  return streamRequest(
    '/cooking/ask/stream',
    { method: 'POST', body: JSON.stringify(input), signal },
    (event) => {
      if (event.type === 'error') throw new Error(event.message);
      if (event.type === 'status') onStatus?.(event);
      if (event.type === 'text-delta') onText(event.delta);
    },
  );
}

export function cookingFeedback(name: string, liked: boolean, locale: string) {
  return request<{ praise: string; improvement: string; nextSuggestion: string }>('/cooking-feedback', {
    method: 'POST',
    body: JSON.stringify({ recipe: { name }, tasteFeedback: liked ? 'liked' : 'disliked', locale }),
  });
}
export function chatStream(body: unknown, signal: AbortSignal, onEvent: (event: StreamEvent) => void) {
  return streamRequest('/chat/stream', { method: 'POST', body: JSON.stringify(body), signal }, onEvent);
}
export async function transcribe(audio: Blob, locale: string, signal?: AbortSignal) {
  const form = new FormData();
  form.append('audio', audio, 'voice.wav');
  form.append('locale', locale);
  return (await request<{ text: string }>('/chat/transcribe', { method: 'POST', body: form, signal })).text;
}
