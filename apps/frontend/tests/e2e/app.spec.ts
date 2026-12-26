import { test, expect, type Page } from '@playwright/test';

const dish = 'Creamy Tomato Chicken Pasta';
const button = (page: Page, name: string) => page.getByRole('button', { name, exact: true });
const send = async (page: Page, message: string) => {
  await page.getByRole('textbox', { name: 'Ask Murphy' }).fill(message);
  await button(page, 'Send').click();
};
const go = async (page: Page, name: string) => {
  const link = page.getByRole('link', { name, exact: true });
  await link.click();
  await expect(link).toHaveAttribute('aria-current', 'page');
};

test('featured recipes rotate, respect reduced motion and pause after a swipe', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.clock.install();
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await page.goto('./');
  const title = page.locator('.hero h1');
  await expect(title).toHaveText(dish);
  await expect(button(page, 'Add photos')).not.toBeVisible();
  await page.clock.fastForward(6500);
  await expect(title).toHaveText(dish);
  await page.emulateMedia({ reducedMotion: 'no-preference' });
  await page.reload();
  await expect(title).toHaveText(dish);
  const quick = page.locator('.shelf').first();
  const titles = quick.locator('.card strong');
  const original = await titles.allTextContents();
  const top = (await quick.boundingBox())!.y;
  await page.clock.fastForward(6500);
  await expect(title).toHaveText('Salmon Crunch Tacos');
  await expect(titles).toHaveText(original);
  expect((await quick.boundingBox())!.y).toBeCloseTo(top, 0);
  await page.mouse.move(60, 200);
  await page.mouse.down();
  await page.mouse.move(300, 200, { steps: 8 });
  await page.mouse.up();
  await expect(title).toHaveText(dish);
  await expect(page.getByRole('dialog')).not.toBeVisible();
  await expect(titles).toHaveText(original);
  await page.clock.fastForward(6500);
  await expect(title).toHaveText(dish);
});

test.describe('Touch gestures', () => {
  test.use({ hasTouch: true, isMobile: true, viewport: { width: 390, height: 844 } });

  test('hero and cooking follow the finger, snap back and keep controls stable', async ({ page }) => {
    await page.goto('./');
    const touch = await page.context().newCDPSession(page);
    const drag = async (selector: string, dx: number) => {
      const slide = page.locator(selector);
      await expect(slide).toBeVisible();
      await slide.evaluate((el) => Promise.all(el.getAnimations().map((a) => a.finished)));
      const box = (await slide.boundingBox())!;
      const x = box.x + box.width / 2 - dx / 2;
      const y = box.y + 108;
      const move = (offset: number, type: 'touchMove' | 'touchStart' = 'touchMove') =>
        touch.send('Input.dispatchTouchEvent', { type, touchPoints: [{ x: x + offset, y }] });
      await move(0, 'touchStart');
      for (let i = 1; i <= 5; i++) await move((dx * i) / 5);
      await expect.poll(async () => (await slide.boundingBox())!.x).toBeCloseTo(box.x + dx, 0);
      await touch.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    };
    const hero = page.locator('.hero h1');
    await expect(hero).toHaveText(dish);
    await page.evaluate(() => document.fonts.ready);
    const rail = page.locator('.shelf').first().locator('.card strong');
    const initial = await rail.allTextContents();
    await drag('.hero-photo', -120);
    await expect(hero).toHaveText('Salmon Crunch Tacos');
    await drag('.hero-photo', -18);
    await expect(hero).toHaveText('Salmon Crunch Tacos');
    await drag('.hero-photo', 120);
    await expect(hero).toHaveText(dish);
    await expect(rail).toHaveText(initial);
    await expect(page.getByRole('dialog')).toHaveCount(0);
    await button(page, 'View recipe').tap();
    await button(page, 'Start cooking').tap();
    const forward = button(page, 'Next step');
    await expect(forward).toBeVisible();
    await page.locator('.guide').evaluate((el) => Promise.all(el.getAnimations().map((a) => a.finished)));
    const top = (await forward.boundingBox())!.y;
    const progress = page.getByRole('progressbar');
    await drag('.step-story', -120);
    await expect(progress).toHaveAttribute('aria-valuenow', '2');
    expect((await forward.boundingBox())!.y).toBeCloseTo(top, 0);
    await drag('.step-story', 120);
    await expect(progress).toHaveAttribute('aria-valuenow', '1');
    await page.emulateMedia({ reducedMotion: 'reduce' });
    await forward.tap();
    await expect(progress).toHaveAttribute('aria-valuenow', '2');
    expect(await page.locator('.step-story').evaluate((el) => el.getAnimations().length)).toBe(0);
  });
});

test('language, favorites, exclusions and browsing survive navigation', async ({ page }) => {
  await page.goto('./');
  await expect(page.locator('h1:visible')).toHaveText(dish);
  await page.locator('.hero .save').click();
  const first = page.locator('.shelf').first().locator('.card strong').first();
  const start = await first.textContent();
  await button(page, 'Next recipes').click();
  await expect(first).not.toHaveText(start!);
  const paged = await first.innerText();
  await button(page, 'Show me another').click();
  await expect(page.locator('h1:visible')).not.toHaveText(dish);
  await expect(first).toHaveText(paged);
  await go(page, 'Cookbooks');
  await expect(button(page, 'Unsave ' + dish)).toBeVisible();
  await button(page, 'Switch to Chinese').click();
  await page.reload();
  await expect(page.getByRole('button', { name: '奶油番茄鸡肉意面 20 分钟' })).toBeVisible();
  await button(page, '切换至英文').click();
  await button(page, 'My kitchen').click();
  await button(page, 'Milk').click();
  await button(page, 'Done').click();
  await expect(page.getByText('Tap a heart to save your first recipe.')).toBeVisible();
  await go(page, 'Home');
  await expect(page.locator('h1:visible')).not.toHaveText(dish);
});

test('offline reload, local search, pause and resume, inline help and rating', async ({ page, context }) => {
  await page.goto('./');
  await page.waitForFunction(() => !!navigator.serviceWorker.controller);
  await context.setOffline(true);
  await page.reload();
  await expect(page.getByText('Offline cookbook', { exact: true })).toBeVisible();
  await go(page, 'Chat');
  await send(page, 'tomato');
  await expect(page.getByText('Here’s what we can make offline.')).toBeVisible();
  const card = page.locator('.chat-cards .card').filter({ hasText: dish });
  await expect
    .poll(() => card.locator('img').evaluate((i: HTMLImageElement) => i.naturalWidth))
    .toBeGreaterThan(0);
  await card.click();
  await button(page, 'Start cooking').click();
  await expect(page.locator('.step-story .adult')).toContainText('Halve the tomatoes');
  await expect(button(page, 'A grown-up is here')).toHaveCount(0);
  await button(page, 'Next step').click();
  await button(page, 'Pause').click();
  await page.reload();
  await go(page, 'Home');
  await page.locator('.resume').click();
  await button(page, 'Continue cooking').click();
  await expect(page.getByText('Step 2 / 4')).toBeVisible();
  for (let i = 2; i <= 4; i++) {
    await expect(button(page, 'A grown-up is here')).toHaveCount(0);
    await button(page, i === 4 ? 'Finish' : 'Next step').click();
  }
  await button(page, 'Love it').click();
  await expect(page.getByText('Thanks for sharing!')).toBeVisible();
  await button(page, 'Done').click();
  await go(page, 'Cookbooks');
  await button(page, 'Cooked').click();
  await expect(page.locator('.card:visible')).toHaveCount(1);
  await button(page, 'Awards').click();
  await expect(page.getByText('My first recipe')).toBeVisible();
});

test('online parsing, streaming recommendations, directions, question and feedback', async ({ page }) => {
  const ingredients = [{ name: 'Tomato', quantity: '1' }];
  const recipe = {
    name: 'Tomato Bowl',
    id: 'recipe_gen_demo',
    ingredients,
    extraIngredients: [],
    estimatedTimeMinutes: 10,
    verifiedExclusions: [],
  };
  await page.route('**/murphy/api/v1/**', (route) => {
    const endpoint = new URL(route.request().url()).pathname.split('/v1/')[1];
    const json = (data: unknown) => route.fulfill({ json: { data } });
    const stream = (event: unknown) =>
      route.fulfill({
        contentType: 'text/event-stream',
        body: 'data: ' + JSON.stringify(event) + '\n\ndata: {"type":"finish"}\n\n',
      });
    const card = (cardType: string, data: unknown) => stream({ type: 'card', cardType, props: { data } });
    switch (endpoint) {
      case 'ingredients/parse-text':
        return json({ ingredients });
      case 'ingredients/knowledge':
        return json({ kidFact: 'Tomatoes are fruit.' });
      case 'chat/stream':
        return route.fulfill({
          contentType: 'text/event-stream',
          body: [
            { type: 'text-delta', delta: 'Try this!' },
            { type: 'card', cardType: 'recipe-card', props: { data: { recipes: [recipe] } } },
            { type: 'finish' },
          ]
            .map((e) => 'data: ' + JSON.stringify(e) + '\n\n')
            .join(''),
        });
      case 'recipes/detail/stream':
        return card('recipe-detail', {
          ...recipe,
          steps: [{ title: 'Prepare', description: 'Wash the tomato.', requiresParentAssist: false }],
        });
      case 'cooking/ask/stream':
        return stream({ type: 'text-delta', delta: 'Use a clean bowl.' });
      case 'cooking-feedback':
        return json({ praise: 'Nice work!', improvement: '', nextSuggestion: '' });
      default:
        return route.abort();
    }
  });
  await page.goto('./#search');
  await send(page, 'one tomato');
  await expect(page.locator('.chat-cards img')).toHaveAttribute('src', /plate\.svg/);
  await page.locator('.chat-cards .card').filter({ hasText: recipe.name }).click();
  await page
    .getByRole('dialog')
    .getByRole('button', { name: 'Save ' + recipe.name })
    .click();
  await button(page, 'Start cooking').click();
  await expect(button(page, 'A grown-up is here')).toHaveCount(0);
  await expect(page.locator('.step-story .adult')).toHaveCount(0);
  await page.getByText('Ask Murphy').click();
  await page.getByPlaceholder('Question about this step').fill('What bowl should I use?');
  await page.getByRole('dialog').getByRole('button', { name: 'Send', exact: true }).click();
  await expect(page.getByText('Use a clean bowl.')).toBeVisible();
  await button(page, 'Finish').click();
  await button(page, 'Love it').click();
  await expect(page.getByText('Nice work!')).toBeVisible();
  await button(page, 'Done').click();
  await go(page, 'Cookbooks');
  await button(page, 'Unsave ' + recipe.name).click();
  await expect(page.getByText('Tap a heart to save your first recipe.')).toBeVisible();
});

test('failure allows retry and a local fallback without losing ingredients', async ({ page }) => {
  let calls = 0;
  await page.route('**/murphy/api/v1/chat/stream', (route) => {
    calls++;
    return route.fulfill({ status: 503, json: {} });
  });
  await page.goto('./#search');
  await send(page, 'tomato');
  await button(page, 'Try again').click();
  await button(page, 'Browse offline').click();
  await expect(page.getByText('Here’s what we can make offline.')).toBeVisible();
  expect(calls).toBe(2);
  await expect(page.locator('.chat-cards .card').first()).toBeVisible();
});

test('phone navigation and dialogs fit small screens', async ({ page }) => {
  await page.goto('./');
  for (const width of [320, 390, 768, 1024, 1440]) {
    await page.setViewportSize({ width, height: 844 });
    for (const tab of ['Home', 'Chat', 'Cookbooks']) {
      await go(page, tab);
      await expect(page.locator('nav [aria-current]')).toHaveText(tab);
      expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(width);
      if (tab === 'Home') {
        await button(page, 'View recipe').click();
        const dialog = page.getByRole('dialog');
        expect(await dialog.evaluate((d) => d.scrollWidth - d.clientWidth)).toBe(0);
        await page.keyboard.press('Escape');
      }
    }
  }
});

test('photo recognition requires confirmation and speech uses the transcript route', async ({ page }) => {
  await page.addInitScript(() => {
    Object.defineProperty(window, 'SpeechRecognition', {
      value: class {
        start() {
          const target = this as unknown as { onresult: (event: unknown) => void; onend: () => void };
          target.onresult({ results: [[{ transcript: 'one egg' }]] });
          target.onend();
        }
      },
    });
  });
  let calls = 0;
  await page.route('**/murphy/api/v1/**', (route) => {
    if (route.request().url().endsWith('/recognize-image')) {
      expect(route.request().headers()['content-type']).toContain('multipart/form-data');
      calls++;
      return route.fulfill({
        json: { data: { ingredients: [{ name: 'Tomato', quantity: '1', confidence: 0.4 }] } },
      });
    }
    const body = route.request().postDataJSON();
    expect(body.ingredients[0].name).toBe('Tomato');
    expect(body.message).toContain('one egg');
    calls++;
    return route.fulfill({
      contentType: 'text/event-stream',
      body: 'data: {"type":"text-delta","delta":"Great pair!"}\n\ndata: {"type":"finish"}\n\n',
    });
  });
  // Match the public site's image policy even when running against Vite.
  await page.route('**/murphy/', async (route) => {
    const response = await route.fetch();
    const headers = response.headers();
    await route.fulfill({
      response,
      headers: {
        ...headers,
        'content-security-policy': headers['content-security-policy'] ?? "img-src 'self' data: https:",
      },
    });
  });
  await page.goto('./#chat');
  const expectPhoto = (selector: string) =>
    expect
      .poll(() => page.locator(selector).evaluate((img: HTMLImageElement) => img.naturalWidth))
      .toBeGreaterThan(0);
  await page
    .locator('input[type=file]')
    .setInputFiles('../ios/MurphyCookbook/Resources/Assets.xcassets/PhonePhotos/tomato.imageset/tomato.jpg');
  await button(page, 'Confirm ingredients: Tomato').click();
  await expectPhoto('.cc-photos img');
  await button(page, 'Dictate').click();
  await button(page, 'Send').click();
  await expect(page.getByText('Great pair!')).toBeVisible();
  await page.reload();
  await expect(page.locator('.talk-media img')).toBeVisible();
  await expectPhoto('.talk-media img');
  expect(calls).toBe(2);
});

test('cooking timer survives pause and can be cancelled', async ({ page }) => {
  await page.goto('./');
  await page.locator('.shelf .card').filter({ hasText: 'Banana Cinnamon' }).first().click();
  await button(page, 'Start cooking').click();
  await expect(button(page, 'A grown-up is here')).toHaveCount(0);
  await button(page, 'Start timer · 5 min').click();
  await button(page, 'Pause').click();
  await go(page, 'Home');
  await page.locator('.resume').click();
  await button(page, 'Continue cooking').click();
  await expect(button(page, 'A grown-up is here')).toHaveCount(0);
  await page.getByRole('button', { name: /Cancel/ }).click();
  await expect(button(page, 'Start timer · 5 min')).toBeVisible();
});

test('Ask Murphy keeps the dish, shopping takes confirmation and chat survives a reload', async ({
  page,
}) => {
  await page.route('**/murphy/api/v1/chat/stream', (route) => {
    expect(route.request().postDataJSON().recipes[0].name).toBe(dish);
    return route.fulfill({
      contentType: 'text/event-stream',
      body: [
        { type: 'text-delta', delta: 'Add these ingredients?' },
        { type: 'card', cardType: 'kitchen-action', props: { data: { action: 'shopping', index: 1 } } },
        { type: 'finish' },
      ]
        .map((e) => 'data: ' + JSON.stringify(e) + '\n\n')
        .join(''),
    });
  });
  await page.goto('./');
  await button(page, 'View recipe').click();
  await button(page, 'More servings').click();
  await button(page, 'Ask Murphy').click();
  await button(page, 'Add to my shopping list').click();
  const confirm = page.getByRole('button', { name: /Add to shopping ·/ });
  await expect(confirm).toBeVisible();
  expect(await page.evaluate(() => localStorage.getItem('murphy.web.shopping'))).toBe('[]');
  await confirm.click();
  await go(page, 'Cookbooks');
  await button(page, 'Shopping').click();
  await expect(button(page, 'Share list')).toBeEnabled();
  await page.reload();
  await button(page, 'Shopping').click();
  await expect(button(page, 'Share list')).toBeEnabled();
  await go(page, 'Chat');
  await button(page, 'New chat').click();
  await button(page, 'Chats').click();
  await page.locator('.drawer-row').getByText(dish).click();
  await expect(page.getByText('Add these ingredients?')).toBeVisible();
  await expect(confirm).toHaveCount(0);
});
test('stop generation and keep text when moving between tabs', async ({ page }) => {
  await page.route('**/murphy/api/v1/chat/stream', async (route) => {
    await new Promise((done) => setTimeout(done, 3000));
    await route.abort().catch(() => {});
  });
  await page.goto('./#chat');
  const draft = page.getByRole('textbox', { name: 'Ask Murphy' });
  await draft.fill('Something with rice');
  await go(page, 'Home');
  await go(page, 'Chat');
  await expect(draft).toHaveValue('Something with rice');
  await button(page, 'Send').click();
  await button(page, 'Stop reply').click();
  await button(page, 'Browse offline').click();
  await expect(page.locator('.chat-cards .card').first()).toBeVisible();
});

test('catalog cards use bundled amounts, directions and photos without a detail request', async ({
  page,
}) => {
  await page.setViewportSize({ width: 1440, height: 900 });
  let detail = false;
  await page.route('**/murphy/api/v1/recipes/detail/stream', (route) => {
    detail = true;
    return route.abort();
  });
  await page.route('**/murphy/api/v1/chat/stream', (route) => {
    const payload = route.request().postDataJSON();
    expect(payload.catalogVersion).toBe('phone-v1');
    const scale = payload.message === 'Make it for four';
    if (scale) expect(payload.recipes[0].name).toBe('Broccoli Chicken Rice Bowls');
    return route.fulfill({
      contentType: 'text/event-stream',
      body: [
        { type: 'text-delta', delta: 'Here you go.' },
        {
          type: 'card',
          cardType: scale ? 'serving-change' : 'recipe-card',
          props: {
            data: scale ? { servings: 4 } : { recipes: [{ id: 'murphy.riceDish', name: 'Wrong title' }] },
          },
        },
        { type: 'finish' },
      ]
        .map((e) => 'data: ' + JSON.stringify(e) + '\n\n')
        .join(''),
    });
  });
  await page.goto('./#chat');
  await go(page, 'Chat');
  await send(page, 'Broccoli and rice');
  const cards = page.locator('.chat-cards .card');
  await expect(cards.first()).toContainText('Broccoli Chicken Rice Bowls');
  await send(page, 'Make it for four');
  await expect(cards.last()).toContainText('4 servings');
  await cards.last().click();
  await expect(page.locator('dialog button.ingredient').first()).toContainText('4 cups');
  await button(page, 'Start cooking').click();
  await expect(page.locator('.step-story .adult')).toContainText('Cut the broccoli');
  await page.locator('.guide').evaluate((el) => Promise.all(el.getAnimations().map((a) => a.finished)));
  const controls = page.locator('.guide > .between');
  const controlsY = (await controls.boundingBox())!.y;
  await button(page, 'Next step').click();
  await expect
    .poll(() => page.locator('.step-photo').evaluate((i: HTMLImageElement) => i.naturalWidth))
    .toBeGreaterThan(0);
  await expect(page.locator('.step-story .adult')).toContainText('Steam the broccoli');
  expect((await controls.boundingBox())!.y).toBeCloseTo(controlsY, 0);
  await button(page, 'Back').click();
  await expect(page.locator('.step-story')).toHaveCount(1);
  await expect(page.locator('.step-story .adult')).toContainText('Cut the broccoli');
  expect(detail).toBe(false);
});

test('slow Chat keeps progress after the first text and offers offline recipes after twenty seconds', async ({
  page,
}) => {
  await page.clock.install();
  await page.addInitScript(() => {
    const fetchOriginal = window.fetch.bind(window);
    window.fetch = (input, init) => {
      if (!String(input).includes('/chat/stream')) return fetchOriginal(input, init);
      return Promise.resolve(
        new Response(
          new ReadableStream({
            start(controller) {
              const encoder = new TextEncoder();
              const send = (event: unknown) =>
                controller.enqueue(encoder.encode('data: ' + JSON.stringify(event) + '\n\n'));
              send({ type: 'status', code: 'catalog', message: 'Loaded 30 recipes' });
              send({ type: 'text-delta', delta: 'I have an idea.' });
              send({ type: 'status', code: 'reply', message: 'Reply started' });
              init?.signal?.addEventListener('abort', () => controller.close());
            },
          }),
          { headers: { 'Content-Type': 'text/event-stream' } },
        ),
      );
    };
  });
  await page.goto('./#chat');
  await send(page, 'tomato');
  await expect(page.getByText('I have an idea.')).toBeVisible();
  const trigger = page.locator('.reply-activity > button');
  await expect(trigger).toContainText('Still replying');
  await trigger.click();
  await expect(page.locator('.reply-activity li')).toHaveCount(3);
  await page.clock.fastForward(8500);
  await expect(trigger).toContainText(/\d+s/);
  await expect(button(page, 'Use offline recipes')).toHaveCount(0);
  await page.clock.fastForward(12500);
  await button(page, 'Use offline recipes').click();
  await expect(page.locator('.chat-cards .card').first()).toBeVisible();
  await expect(page.locator('.reply-activity')).toHaveCount(0);
  await expect(page.getByRole('alert')).toHaveCount(0);
});

test('a completed reply folds its public timeline and keeps it on reload', async ({ page }) => {
  await page.route('**/murphy/api/v1/chat/stream', (route) =>
    route.fulfill({
      contentType: 'text/event-stream',
      body: [
        { type: 'status', message: 'Checking ingredients' },
        { type: 'text-delta', delta: 'Ready to cook.' },
        { type: 'status', code: 'matched', message: 'Found a match' },
        { type: 'finish' },
      ]
        .map((event) => 'data: ' + JSON.stringify(event) + '\n\n')
        .join(': keep-alive\n\n'),
    }),
  );
  await page.goto('./#chat');
  await send(page, 'tomato');
  const trigger = page.locator('.reply-activity > button');
  await expect(trigger).toContainText('Completed in');
  await expect(trigger).toHaveAttribute('aria-expanded', 'false');
  await page.reload();
  await trigger.click();
  await expect(page.locator('.reply-activity li').last()).toContainText('Found a match');
  await expect(page.getByText('Ready to cook.')).toBeVisible();
});

test('step narration plays cloud audio, stops on navigation and falls back only on failure', async ({ page }) => {
  await page.addInitScript(() => {
    Object.defineProperty(window, 'Audio', {
      value: class {
        src = '';
        async play() {
          document.body.dataset.played = this.src;
        }
        pause() {
          document.body.dataset.paused = this.src;
        }
      },
    });
    window.speechSynthesis.speak = (utterance) => {
      document.body.dataset.spoken = utterance.text;
    };
  });
  const requests: { text: string; locale: string }[] = [];
  await page.route('**/api/v1/chat/speech', async (route) => {
    requests.push(route.request().postDataJSON());
    if (requests.length === 1) {
      await route.fulfill({ contentType: 'audio/mpeg', body: 'ID3' });
    } else {
      await route.fulfill({ status: 503 });
    }
  });
  await page.goto('./');
  await button(page, 'View recipe').click();
  await button(page, 'Start cooking').click();
  await button(page, 'Read step aloud').click();
  const body = page.locator('body');
  await expect(body).toHaveAttribute('data-played', /^blob:/);
  expect(requests[0].locale).toBe('en');
  expect(requests[0].text).toMatch(/Get ready/);
  await button(page, 'Next step').click();
  await expect(body).toHaveAttribute('data-paused', /^blob:/);
  await expect(body).not.toHaveAttribute('data-spoken', /.+/);
  await button(page, 'Read step aloud').click();
  await expect(body).toHaveAttribute('data-spoken', /.+/);
  expect(await body.getAttribute('data-spoken')).toBe(requests[1].text);
});
