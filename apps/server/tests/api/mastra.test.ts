import test from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import { createApp } from '../../app.js';
import { checkFoods, protect } from '../../mastra/kitchen.js';
import { ObjectStream } from '../../mastra/runtime.js';

const ingredients = [{ name: 'tomato', quantity: '2', source: 'manual' }];
const card = {
  name: 'Salad',
  ingredients,
  difficulty: 'easy',
  estimatedTimeMinutes: 10,
  nutritionSummary: 'Vitamin C',
};
const step = { title: 'Slice', description: 'Cut tomatoes.', childAction: 'Use a knife.' };
const base = '/api/v1/';
function stream(value: unknown, split = 6) {
  const str = JSON.stringify(value);
  const chunks = [str.slice(0, split), str.slice(split), ''].map(
    (content, i) =>
      'data: ' +
      JSON.stringify({
        id: 'test',
        created: 1,
        model: 'test',
        object: 'chat.completion.chunk',
        choices: [{ index: 0, delta: { content }, finish_reason: i === 2 ? 'stop' : null }],
      }) +
      '\n\n',
  );
  return new Response(chunks.join('') + 'data: [DONE]\n\n', {
    headers: { 'content-type': 'text/event-stream' },
  });
}

test('stream parser withholds unfinished strings and nested objects', () => {
  const parser = new ObjectStream();
  const data = [{ name: '{ quoted " }', ingredients }, step];
  const seen = JSON.stringify(data)
    .split('')
    .flatMap((ch) => parser.push(ch));
  assert.deepEqual(seen, data);
  parser.push('{"unfinished":');
  assert.throws(() => parser.finish());
});
test('food restrictions and adult actions override model output', () => {
  for (const [key, name] of [
    ['Milk', 'Parmesan'],
    ['Eggs', '蛋黄'],
    ['Wheat', 'flour'],
    ['Tree nuts', 'almonds'],
    ['Soy', '豆腐'],
    ['Sesame', 'tahini'],
    ['Shellfish', 'shrimp'],
    ['Peanuts', '花生'],
    ['Fish', 'salmon'],
    ['Coconut', '椰汁'],
  ]) {
    assert.throws(() => checkFoods([{ name }], [key]));
  }
  const protectedStep = protect(step, 0, true);
  assert.equal(protectedStep.requiresParentAssist, true);
  assert.equal(protectedStep.childAction, undefined);
  assert.doesNotMatch(protectedStep.description, /Cut/);
  assert.match(protectedStep.parentAction!, /Cut/);
});
test('Mastra workflows and API contract against a controlled provider stream', async (t) => {
  process.env.SILICONFLOW_API_KEY = 'test';
  let payload: unknown = { ingredients };
  const fetcher = t.mock.method(globalThis, 'fetch', async () => stream(payload));
  const app = request(createApp());
  for (const path of ['parse-text', 'normalize', 'parse-voice']) {
    const result = await app
      .post(base + 'ingredients/' + path)
      .send({ text: 'tomato', transcript: 'tomato', locale: 'en' })
      .expect(200);
    assert.equal(result.body.data.ingredients[0].name, 'tomato');
  }
  payload = { ingredients: [{ ...ingredients[0], confidence: 0.51 }] };
  const photo = await app
    .post(base + 'ingredients/recognize-image')
    .attach('image', Buffer.from([0xff, 0xd8, 0xff]), 'test.jpg')
    .expect(200);
  assert.equal(photo.body.data.ingredients[0].confidence, 0.51);
  payload = [card, { ...card, name: 'Tomato bowl' }];
  const response = await app
    .post(base + 'recipes/recommend/stream')
    .send({ ingredients, locale: 'en', profile: { allergens: ['Milk'] } })
    .expect(200);
  const events = response.text
    .trim()
    .split('\n\n')
    .map((line) => JSON.parse(line.slice(6)));
  assert.deepEqual(
    events.map((e) => e.type),
    ['card', 'card', 'finish'],
  );
  const recipe = events[0].props.data.recipes[0];
  assert.deepEqual(recipe.verifiedExclusions, ['Milk']);
  assert.equal(events[1].props.data.recipes.length, 2);
  payload = [step, { title: 'Mix', description: 'Mix.' }, { title: 'Serve', description: 'Serve.' }];
  const detail = await app
    .post(base + 'recipes/detail/stream')
    .send({ recipe, ingredients, locale: 'en' })
    .expect(200);
  assert.match(detail.text, /"code":"directions".*"code":"composing".*Step 3 ready.*recipe-detail/s);
  assert.match(detail.text, /"requiresParentAssist":true/);
  payload = [{ sentence: 'Use a knife.' }];
  const ask = await app
    .post(base + 'cooking/ask/stream')
    .send({ recipe: 'Salad', step: 'Slice', ingredients: ['tomato'], question: 'How?', locale: 'en' })
    .expect(200);
  assert.match(ask.text, /"code":"question".*"code":"composing".*grown-up/s);
  assert.doesNotMatch(ask.text, /Use a knife/);
  payload = {
    name: 'tomato',
    kidFact: 'red',
    origin: 'America',
    growingClimate: 'warm',
    nutritionValues: ['C'],
    bestPairings: ['rice'],
    safetyNote: 'Wash.',
  };
  await app
    .post(base + 'ingredients/knowledge')
    .send({ name: 'tomato' })
    .expect(200);
  payload = { praise: 'Nice!', improvement: 'Practice.', nextSuggestion: 'Salad.' };
  await app
    .post(base + 'cooking-feedback')
    .send({ recipe })
    .expect(200);
  const before = fetcher.mock.callCount();
  payload = [{ ...card, ingredients: [{ name: 'cheese' }] }];
  await app
    .post(base + 'recipes/recommend')
    .send({ ingredients, profile: { allergens: ['Milk'] } })
    .expect(502);
  assert.equal(fetcher.mock.callCount() - before, 2);
  delete process.env.SILICONFLOW_API_KEY;
  await app
    .post(base + 'ingredients/normalize')
    .send({ text: 'tomato' })
    .expect(502);
});
test('production denies debug, household and unconfigured admin. All aliases share a limit', async (t) => {
  process.env.NODE_ENV = 'production';
  process.env.AI_MINUTE_LIMIT = '2';
  t.after(() => {
    delete process.env.AI_MINUTE_LIMIT;
    process.env.NODE_ENV = 'test';
  });
  const app = request(createApp());
  await app.get('/health').expect(200);
  await app.get(base + 'debug/llm-logs').expect(404);
  await app.get(base + 'child-profiles').expect(404);
  await app
    .post(base + 'video-config/auth')
    .send({})
    .expect(401);
  await app.post('/api/ingredients/normalize').send({}).expect(400);
  await app.post('/v1/ingredients/parse-text').send({}).expect(429);
});

test('an image over 10 MiB is rejected before reaching any provider', async () => {
  await request(createApp())
    .post(base + 'ingredients/recognize-image')
    .attach('image', Buffer.alloc(10 * 1024 * 1024 + 1), 'test.jpg')
    .expect(413);
});

test('a partial stream never retries and duplicates the first recipe', async (t) => {
  process.env.SILICONFLOW_API_KEY = 'test';
  const provider = t.mock.method(globalThis, 'fetch', async () => stream([card, { name: 'invalid' }]));
  const result = await request(createApp())
    .post(base + 'recommendations/recipes/stream')
    .send({ ingredients, locale: 'en' })
    .expect(200);
  assert.equal(provider.mock.callCount(), 1);
  const events = result.text
    .trim()
    .split('\n\n')
    .map((line) => JSON.parse(line.slice(6)).type);
  assert.deepEqual(events, ['card', 'error', 'finish']);
  delete process.env.SILICONFLOW_API_KEY;
});

test('Chat streams validated meal snapshots and proposes a local action in context', async (t) => {
  process.env.SILICONFLOW_API_KEY = 'test';
  const greeting = { tool: 'say', text: 'Here you go!' };
  let output: unknown[] = [greeting, { tool: 'recipe', ...card }, { tool: 'recipe', ...card, name: 'Soup' }];
  const provider = t.mock.method(globalThis, 'fetch', async () => stream(output));
  const post = (body: Record<string, unknown>) =>
    request(createApp())
      .post(base + 'chat/stream')
      .send(body);
  await post({ message: ' ' }).expect(400);
  await post({ message: 'what can I make', ingredients: Array(31).fill(ingredients[0]) }).expect(400);
  const answer = await post({ message: 'Two tomato dishes' }).expect(200);
  assert.match(answer.text, /Here you go/);
  assert.equal(answer.text.match(/recipe-card/g)?.length, 2);
  assert.match(answer.text, /Soup/);
  output = [greeting, { tool: 'save', index: 1 }];
  const next = await post({
    message: 'Add the second to shopping',
    history: [{ role: 'user', text: 'Two tomato dishes' }],
    recipes: [card, { ...card, name: 'Soup' }],
  }).expect(200);
  assert.match(next.text, /"action":"shopping","index":2/);
  assert.match(JSON.stringify(provider.mock.calls.at(-1)?.arguments), /Two tomato dishes/);
  const invalid = await post({ message: 'Add the second' }).expect(200);
  assert.doesNotMatch(invalid.text, /kitchen-action/);
  assert.match(invalid.text, /"error"/);
  output = [greeting, { tool: 'recipe', ...card, ingredients: [{ name: 'almonds' }] }];
  const blocked = await post({ message: 'ideas', allergens: ['tree nuts'] }).expect(200);
  assert.doesNotMatch(blocked.text, /recipe-card|almonds/);
  assert.match(blocked.text, /"error"/);
});

test('serving changes use a single existing dish and are opt-in', async (t) => {
  process.env.SILICONFLOW_API_KEY = 'test';
  t.after(() => {
    delete process.env.SILICONFLOW_API_KEY;
  });
  const say = { tool: 'say', text: 'Ready!' };
  let output: unknown[] = [say, { tool: 'scale', servings: 4 }];
  t.mock.method(globalThis, 'fetch', async () => stream(output));
  const post = (extra: Record<string, unknown>) =>
    request(createApp())
      .post(base + 'chat/stream')
      .send({
        message: '改成四人份',
        locale: 'zh',
        recipes: [{ ...card, servings: 2 }],
        supportsServingCards: true,
        ...extra,
      });
  for (const message of ['改成四人份', 'Make it for four']) {
    const answer = await post({ message }).expect(200);
    assert.match(answer.text, /"cardType":"serving-change".*"servings":4/);
    assert.doesNotMatch(answer.text, /recipe-card|kitchen-action|"error"/);
  }
  for (const extra of [
    { supportsServingCards: false },
    { recipes: [card, card] },
    { allergens: ['tomato'] },
  ]) {
    const answer = await post(extra);
    assert.doesNotMatch(answer.text, /serving-change/);
    assert.match(answer.text, /GENERATION_FAILED/);
  }
  output = [say, { tool: 'scale', servings: 13 }];
  assert.match((await post({ message: 'Serve thirteen' })).text, /GENERATION_FAILED/);
  output = [say, { tool: 'scale', servings: 6 }];
  assert.match((await post({ message: 'Can we feed six?' })).text, /"servings":6/);
});

test('model deadline sends a typed error followed by finish', async (t) => {
  const old = process.env.MODEL_TIMEOUT_MS;
  process.env.SILICONFLOW_API_KEY = 'test';
  process.env.MODEL_TIMEOUT_MS = '15';
  t.after(() => {
    delete process.env.SILICONFLOW_API_KEY;
    if (old === undefined) delete process.env.MODEL_TIMEOUT_MS;
    else process.env.MODEL_TIMEOUT_MS = old;
  });
  t.mock.method(globalThis, 'fetch', async () => {
    await new Promise((resolve) => setTimeout(resolve, 50));
    return stream([{ tool: 'say', text: 'Late' }]);
  });
  const answer = await request(createApp())
    .post(base + 'chat/stream')
    .send({ message: 'Ideas?' });
  assert.equal(answer.text.match(/"code":"retry"/g)?.length, 1);
  assert.doesNotMatch(answer.text, /Late/);
  assert.match(answer.text, /MODEL_TIMEOUT.*\n\ndata: .*finish/s);
});

test('Chat sends the versioned library outside conversation ordinals and resolves only trusted dishes', async (t) => {
  process.env.SILICONFLOW_API_KEY = 'test';
  t.after(() => {
    delete process.env.SILICONFLOW_API_KEY;
  });
  const greeting = { tool: 'say', text: 'Dinner ideas' };
  const pick = { tool: 'catalog', id: 'murphy.riceDish' };
  let output: unknown[] = [greeting, pick, { tool: 'recipe', ...card }];
  let prompt = '';
  t.mock.method(globalThis, 'fetch', async (_: unknown, init?: RequestInit) => {
    prompt = JSON.parse(String(init?.body)).messages.at(-1).content;
    return stream(output);
  });
  const post = (extra = {}) =>
    request(createApp())
      .post(base + 'chat/stream')
      .send({
        catalogVersion: 'phone-v1',
        message: '西兰花鸡肉饭',
        ingredients,
        recipes: [card],
        ...extra,
      });
  const response = await post();
  const { data } = JSON.parse(prompt);
  assert.equal(data.catalog.length, 30);
  assert.equal(new Set(data.catalog.map((d: { id: string }) => d.id)).size, 30);
  assert.equal(
    data.catalog.reduce((n: number, d: { stepPhotos: number }) => n + d.stepPhotos, 0),
    70,
  );
  assert.equal(data.recipes.length, 1);
  assert.match(prompt, /金黄豆腐碗/);
  const events = response.text
    .trim()
    .split('\n\n')
    .filter((line) => line.startsWith('data: '))
    .map((line) => JSON.parse(line.slice(6)));
  const stages = events.filter((e) => e.type === 'status');
  assert.deepEqual(
    stages.map((e) => e.code),
    ['received', 'catalog', 'ingredients', 'composing', 'reply', 'matched', 'recipe'],
  );
  assert.ok(
    stages.every((e, i) => Number.isInteger(e.elapsedMs) && e.elapsedMs >= (stages[i - 1]?.elapsedMs ?? 0)),
  );
  assert.ok(events.findIndex((e) => e.type === 'text-delta') < events.findIndex((e) => e.code === 'matched'));
  assert.equal(events.at(-1).type, 'finish');
  assert.match(response.text, /murphy.riceDish/);
  assert.match(response.text, /Broccoli Chicken Rice Bowls/);
  assert.match(response.text, /recipe_gen_/);
  assert.doesNotMatch(response.text, /"error"/);
  output = [greeting, pick];
  for (const extra of [{ allergens: ['Soy'] }, { catalogVersion: 'unknown' }]) {
    const blocked = await post(extra);
    assert.doesNotMatch(blocked.text, /recipe-card/);
    assert.match(blocked.text, /GENERATION_FAILED/);
  }
  for (const invalid of [
    { ...pick, id: 'murphy.forged' },
    { ...pick, ingredients },
  ]) {
    output = [greeting, invalid];
    assert.doesNotMatch((await post()).text, /recipe-card/);
  }
  output = [greeting, { tool: 'shopping', index: 1 }];
  const action = await post({ message: 'Add to my shopping list' });
  assert.match(action.text, /"action":"shopping","index":1/);
});

test('progress precedes validated content and never leaks rejected output during retry', async (t) => {
  process.env.SILICONFLOW_API_KEY = 'test';
  t.after(() => {
    delete process.env.SILICONFLOW_API_KEY;
  });
  let attempt = 0;
  t.mock.method(globalThis, 'fetch', async () =>
    stream(
      ++attempt === 1 ? [{ tool: 'say', text: 'almond milk' }] : [{ tool: 'say', text: 'Fresh fruit!' }],
    ),
  );
  const response = await request(createApp())
    .post(base + 'chat/stream')
    .send({ message: 'What should I eat?', locale: 'zh', allergens: ['Milk'] })
    .expect(200);
  assert.match(
    response.text,
    /已收到你的消息.*正在整理回复.*正在重新尝试.*正在整理回复.*Fresh fruit!.*finish/s,
  );
  assert.doesNotMatch(response.text, /almond|milk|catalog|recipe-card|error/);
});

test('a card in flight announces work without forwarding any unverified ingredients', async (t) => {
  process.env.SILICONFLOW_API_KEY = 'test';
  t.after(() => {
    delete process.env.SILICONFLOW_API_KEY;
  });
  const payload = [
    { tool: 'say', text: 'An idea' },
    { tool: 'recipe', ...card, ingredients: [{ name: 'almonds' }] },
  ];
  const split = JSON.stringify(payload).indexOf('almonds') + 7;
  t.mock.method(globalThis, 'fetch', async () => stream(payload, split));
  const res = await request(createApp())
    .post(base + 'chat/stream')
    .send({ message: 'Lunch', allergens: ['Tree nuts'] });
  assert.match(res.text, /text-delta.*preparing_card.*GENERATION_FAILED.*finish/s);
  assert.doesNotMatch(res.text, /almonds|recipe-card|"code":"recipe"/);
});
