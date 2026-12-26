import { progressReporter, type ProgressEvent } from './progress.js';
import { randomUUID } from 'node:crypto';
import { createTool } from '@mastra/core/tools';
import { z } from 'zod';
import { catalogVersion, chatCatalog, localCard } from './catalog.js';
import { run } from './runtime.js';
import { summary, checkFoods, hazard } from './kitchen.js';

const label = z.string().trim().min(1).max(600);
const items = z
  .array(z.object({ name: label, quantity: z.string().max(80).default('') }))
  .max(30)
  .default([]);
export const chatInput = z.object({
  catalogVersion: z.string().max(40).optional(),
  supportsServingCards: z.boolean().optional(),
  locale: z.enum(['en', 'zh']).default('en'),
  message: z.string().trim().min(1).max(2000),
  history: z
    .array(z.object({ role: z.enum(['user', 'assistant']), text: z.string().max(2000) }))
    .max(20)
    .default([]),
  recipes: z
    .array(
      z.object({ name: label, ingredients: items, servings: z.number().int().min(1).max(12).optional() }),
    )
    .max(3)
    .default([]),
  ingredients: items,
  favorites: z.array(label).max(30).default([]),
  memory: z.array(label).max(20).default([]),
  allergens: z.array(label).max(16).default([]),
});
const action = z.discriminatedUnion('tool', [
  z.object({ tool: z.enum(['save', 'shopping', 'cook']), index: z.coerce.number().int().min(1).max(3) }),
  z.object({ tool: z.literal('remember'), value: z.string().trim().min(1).max(160) }),
]);
const proposal = createTool({
  id: 'propose-kitchen-action',
  description: 'Request a local kitchen action. The user must confirm on this device.',
  inputSchema: action,
  execute: async (input) => {
    const { tool, ...fields } = input;
    return { action: tool, ...fields };
  },
});
const recipe = summary.extend({
  tool: z.literal('recipe'),
  servings: z.coerce.number().int().min(1).max(12).default(2),
});
const scale = z.object({
  tool: z.literal('scale'),
  servings: z.coerce.number().int().min(1).max(12),
});
const output = z.union([
  z.object({ tool: z.literal('say'), text: z.string().trim().min(1).max(1600) }),
  recipe,
  z.object({ tool: z.literal('catalog'), id: label }).strict(),
  action,
  scale,
]);
const protocol = `Return a JSON array of flat objects only. Always start with {"tool":"say","text":"a short personal reply in the requested language"}.
For a question, substitution, or nutrition advice, answer directly in 1-4 short say objects. If a photo item is uncertain, ask before recommending it. Include a grown-up warning for dangerous work. Do not mention excluded foods, even to say they are absent.
A standalone list of ingredients or quantities (such as "两个鸡蛋") is a request for recipe suggestions. Combine it with data.ingredients, including reviewed photo ingredients. When the foods are clear, provide a card immediately without asking which meal the user wants. For meal inspiration, visible ingredients or a day plan, follow the greeting with one to three distinct meals. A new dish uses an object like {"tool":"recipe","name":"localized title","englishName":"English dish name","difficulty":"easy","estimatedTimeMinutes":15,"servings":2,"ingredients":[{"name":"tomato","quantity":"2"}],"nutritionSummary":"short summary","fitReasons":["why it fits"]}. Include ALL ingredients with amounts. Difficulty easy/medium/hard. Use available ingredients and water when supplied. A single revised meal needs only one recipe. Resolve ordinals against recipes in order (1-based). Honor memory, allergies, favorites and earlier constraints.
Only on an explicit user request to save, start cooking or add ingredients to shopping, return one {"tool":"save","index":1} using tool save/cook/shopping and index of the referenced recipe. Only for an explicit request to remember a food preference return {"tool":"remember","value":"short preference"}. Always ask for confirmation and never claim to have changed settings.`;
const reuse = `Use data.catalog as a reference library only. Never count it as the user's current recipes or pantry. For a named dish, synonym, or matching ingredients, prefer an eligible exact catalog match FIRST. Return {"tool":"catalog","id":"<exact id from catalog>"} only for that card. For a named recipe request, give one card, not a wall of directions. Never rewrite a catalog recipe, invent IDs or add fields to the reference. Respect ingredients, exclusions and time. If ingredients are restricted to those provided, skip matches needing missing items. A loose ingredient search may suggest a match with additional ingredients if you mention what is needed. For a changed ingredient, requested variation or original idea use a new recipe object. Mix catalog and new dishes when useful, never duplicate a meal or pad the results. Up to three cards total. Questions and actions about existing recipes still use data.recipes, never the catalog index.`;
type Event =
  | ProgressEvent
  | { type: 'text-delta'; id: string; delta: string }
  | { type: 'card'; id: string; cardType: string; props: Record<string, unknown> };
// A named destination takes precedence over a model confusing "save" and "add to shopping".
function shoppingIntent(message: string, count: number) {
  if (!count || /\b(not|never|remove|delete)\b|n['’]t|别|不|移除|删除/i.test(message)) return;
  if (
    !/(?:\b(?:add|put|save|send)\b.*\b(?:shopping|grocery|groceries)\b|(?:加入|放入|添加|存到|加到).*(?:购物|采购|买菜))/i.test(
      message,
    )
  )
    return;
  const ordinals = [/\b(first|1st)\b|第[一1]/i, /\b(second|2nd)\b|第[二2]/i, /\b(third|3rd)\b|第[三3]/i];
  const hits = ordinals.flatMap((pattern, i) => (pattern.test(message) ? [i + 1] : []));
  const index = hits.length === 1 ? hits[0] : !hits.length && count === 1 ? 1 : undefined;
  if (index && index <= count) return { tool: 'shopping' as const, index };
}

export async function converse(
  input: z.infer<typeof chatInput>,
  signal: AbortSignal,
  send: (event: Event) => void,
) {
  const en = input.locale === 'en';
  const { report, onProgress } = progressReporter(input.locale, send);
  report('received', 'Request received', '已收到你的消息');
  const requested = shoppingIntent(input.message, input.recipes.length);
  const scalable =
    input.supportsServingCards &&
    input.recipes.length === 1 &&
    input.recipes[0].ingredients.length > 0 &&
    !input.ingredients.length &&
    !requested;
  const four = scalable && /^(改成四人份|make it for four)$/i.test(input.message);
  const scaleInstruction = scalable
    ? ' For a serving-count change alone, return a short say and {"tool":"scale","servings":N} for the requested integer from 1 to 12. The device calculates quantities. Do not write amounts or generate a recipe for this operation.'
    : '';
  const instruction = four
    ? 'Return exactly [{"tool":"say","text":"a short acknowledgement in the requested language"},{"tool":"scale","servings":4}]. The user wants the current recipe for four. Do not write quantities or instructions.'
    : requested
      ? protocol +
        ' The user selected a shopping list destination. Return a short confirmation question and ' +
        JSON.stringify(requested) +
        ' only.'
      : protocol + scaleInstruction;
  const library = input.catalogVersion === catalogVersion ? chatCatalog(input.allergens) : [];
  const cards: Record<string, unknown>[] = [];
  let spoke = false,
    warned = false;
  if (four) report('scaling', 'Preparing four servings…', '正在准备四人份用量…');
  else if (requested) report('shopping', 'Preparing your shopping list…', '正在整理购物清单…');
  else {
    if (library.length)
      report('catalog', `Loaded ${library.length} recipes`, `已载入 ${library.length} 道内置菜谱`);
    if (input.ingredients.length)
      report('ingredients', 'Finding ideas for your ingredients…', '正在根据食材挑选菜谱…');
    else if (input.recipes.length) report('context', 'Reviewing your dishes…', '正在查看上下文中的菜谱…');
    else report('generating', 'Working on your request…', '正在准备回答…');
  }
  const results = await run(
    'chat',
    library.length ? { ...input, catalog: library } : input,
    library.length && !four && !requested ? instruction + '\n' + reuse : instruction,
    (raw, i) => {
      const part = output.parse(raw);
      if (i > 7 || (!i && part.tool !== 'say')) throw new Error('Invalid chat turn');
      if (part.tool === 'scale' && (!scalable || cards.length)) throw new Error('Invalid serving change');
      if (four && part.tool !== 'say' && part.tool !== 'scale') throw new Error('Unexpected serving output');
      if (part.tool === 'say' || part.tool === 'recipe') checkFoods(part, input.allergens);
      if (part.tool === 'catalog') {
        const choice = library.find((d) => d.id === part.id);
        if (requested || !choice?.eligible || cards.length >= 3 || cards.some((d) => d.id === part.id))
          throw new Error('Invalid catalog selection');
      }
      if (requested && part.tool === 'recipe') throw new Error('Unexpected recipe');
      if (part.tool === 'recipe' && (cards.length >= 3 || part.extraIngredients.length))
        throw new Error('Invalid recipe');
      return part;
    },
    {
      locale: input.locale,
      signal,
      onProgress,
      onItem(raw) {
        const part = raw as z.infer<typeof output>;
        if (part.tool === 'say') {
          let text = part.text;
          if (!warned && hazard.test(text) && !/grown[- ]?up|adult|大人|家长/i.test(text)) {
            warned = true;
            text =
              (en
                ? 'Let a grown-up handle sharp tools, heat and raw meat or eggs. '
                : '刀具、加热和生肉生蛋请交给大人处理。') + text;
          }
          send({ type: 'text-delta', id: 'answer', delta: (spoke ? '\n' : '') + text });
          if (!spoke) report('reply', 'Reply started', '已开始回复');
          spoke = true;
        } else if (part.tool === 'recipe' || part.tool === 'catalog') {
          if (part.tool === 'catalog') {
            const match = library.find((d) => d.id === part.id)!;
            cards.push(localCard(match));
            report('matched', 'Found ' + match.name, '已匹配' + match.zh);
          } else {
            const { tool, ...dish } = part;
            cards.push({
              ...dish,
              id: 'recipe_gen_' + randomUUID(),
              englishName: dish.englishName ?? dish.name,
              ageRange: '7–12',
              nameLearning: { characters: [] },
              verifiedExclusions: input.allergens,
              canCookWithCurrentIngredients: true,
            });
          }
          if (part.tool === 'recipe')
            report('recipe', `Recipe ${cards.length} ready`, `第 ${cards.length} 张菜谱卡片已就绪`);
          send({
            type: 'card',
            id: 'meals',
            cardType: 'recipe-card',
            props: { data: { recipes: [...cards] } },
          });
        }
      },
    },
  );
  signal.throwIfAborted();
  const shortcut = four ? { tool: 'scale' as const, servings: 4 } : requested;
  for (const part of shortcut ? [shortcut] : results) {
    if (part.tool === 'say' || part.tool === 'recipe' || part.tool === 'catalog') continue;
    if (part.tool === 'scale') {
      if (cards.length) throw new Error('Ambiguous serving change');
      checkFoods(input.recipes[0], input.allergens);
      report('scaled', `Serving count set to ${part.servings}`, `已确定 ${part.servings} 人份`);
      send({
        type: 'card',
        id: 'servings',
        cardType: 'serving-change',
        props: { data: { servings: part.servings } },
      });
      break;
    }
    if ('index' in part) {
      const target = (cards.length ? cards : input.recipes)[part.index - 1];
      if (!target) throw new Error('No such recipe');
      checkFoods(target, input.allergens);
    }
    const data = await proposal.execute!(part, {});
    report('proposal', 'Ready for your confirmation', '已准备好，等你确认');
    send({ type: 'card', id: 'confirm', cardType: 'kitchen-action', props: { data } });
    break;
  }
}
