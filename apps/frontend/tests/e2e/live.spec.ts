import { expect, test, type Page } from '@playwright/test';

test.skip(process.env.MURPHY_LIVE_WEB !== '1', 'Requires explicit production opt-in');
const click = (page: Page, name: string) => page.getByRole('button', { name, exact: true }).click();
async function request(page: Page, endpoint: string, action: () => Promise<void>) {
  const [response] = await Promise.all([
    page.waitForResponse(
      (r) => new URL(r.url()).pathname === '/murphy/api/v1/' + endpoint && r.request().method() === 'POST',
      { timeout: 110000 },
    ),
    action(),
  ]);
  expect(response.status(), endpoint).toBe(200);
  await response.finished();
  if (endpoint.endsWith('/stream')) expect(response.headers()['content-type']).toContain('text/event-stream');
  await expect(page.getByRole('alert')).toHaveCount(0);
  return response;
}
async function capture(page: Page, name: string) {
  if (!process.env.MURPHY_SCREENSHOTS) return;
  await page.evaluate(async () => {
    await document.fonts.ready;
    await Promise.all(
      Array.from(document.images)
        .filter((image) => {
          const { top, bottom } = image.getBoundingClientRect();
          return top < innerHeight && bottom > 0;
        })
        .map((image) => image.decode()),
    );
  });
  await page.screenshot({
    path: process.env.MURPHY_SCREENSHOTS + '/' + name + '.png',
    animations: 'disabled',
  });
}
test('live Mastra follows a typed ingredient list to a completed meal and persisted cookbook', async ({
  page,
}) => {
  test.setTimeout(480000);
  await page.goto('./');
  await expect(page.locator('h1:visible')).toHaveText('Creamy Tomato Chicken Pasta');
  await capture(page, 'Home');
  await click(page, 'My kitchen');
  await click(page, 'Milk');
  await click(page, 'Done');
  await page.getByRole('link', { name: 'Chat', exact: true }).click();
  await capture(page, 'Chat');
  await page
    .getByRole('textbox', { name: 'Ask Murphy' })
    .fill('Invent one original tomato and lentil soup using no dairy.');
  await request(page, 'chat/stream', () => click(page, 'Send'));
  await expect(page.locator('.chat-cards .card')).toHaveCount(1);
  const card = page.locator('.card:visible').first();
  await card.scrollIntoViewIfNeeded();
  await capture(page, 'Recommendations');
  const name = await card.locator('strong').innerText();
  await request(page, 'recipes/detail/stream', () => card.click());
  const detail = page.getByRole('dialog', { name });
  await expect(detail).toBeVisible();
  await detail.locator('button.ingredient').first().click();
  await expect(detail.locator('button.ingredient').first()).toHaveAttribute('aria-pressed', 'true');
  await detail.locator('.save').click();
  await capture(page, 'Directions');
  await click(page, 'Start cooking');
  await expect(page.getByText('A grown-up is here')).toHaveCount(0);
  await page.getByText('Ask Murphy').click();
  await page.getByPlaceholder('Question about this step').fill('How can I help a grown-up safely?');
  await request(page, 'cooking/ask/stream', () =>
    page.getByRole('dialog').getByRole('button', { name: 'Send', exact: true }).click(),
  );
  await expect(page.locator('.assistant')).not.toBeEmpty();
  await capture(page, 'Answer');
  await click(page, 'Pause');
  await page.reload();
  await page.getByRole('link', { name: 'Home', exact: true }).click();
  await page.locator('.resume').click();
  await click(page, 'Continue cooking');
  for (let n = 0; n < 24; n++) {
    await expect(page.getByText('A grown-up is here')).toHaveCount(0);
    if (await page.getByRole('button', { name: 'Finish', exact: true }).isVisible()) {
      await click(page, 'Finish');
      break;
    }
    await click(page, 'Next step');
  }
  const feedback = await request(page, 'cooking-feedback', () => click(page, 'Love it'));
  const result = (await feedback.json()).data;
  expect(result.praise).toBeTruthy();
  await expect(page.locator('dialog [role=status]')).toContainText(result.praise);
  await capture(page, 'Feedback');
  await click(page, 'Done');
  await page.getByRole('link', { name: 'Cookbooks' }).click();
  await page.reload();
  for (const tab of ['Saved', 'Cooked', 'History']) {
    await click(page, tab);
    await expect(page.locator('.card:visible strong').first()).toHaveText(name);
  }
  await click(page, 'Awards');
  await expect(page.getByText('My first recipe')).toBeVisible();
});
test('live Chinese photo recognition and voice transcript use real APIs on a phone viewport', async ({
  page,
}) => {
  await page.setViewportSize({ width: 390, height: 844 });
  // Supply only the browser transcription result. Both recognition requests go to production.
  await page.addInitScript(() => {
    Object.defineProperty(window, 'SpeechRecognition', {
      value: class {
        onresult!: (event: unknown) => void;
        onend!: () => void;
        start() {
          this.onresult({ results: [[{ transcript: '两个鸡蛋' }]] });
          this.onend();
        }
      },
    });
  });
  await page.goto('./');
  await click(page, 'Switch to Chinese');
  await expect(page.locator('h1:visible')).toHaveText('奶油番茄鸡肉意面');
  await capture(page, 'Chinese-Home');
  await page.getByRole('link', { name: 'Chat', exact: true }).click();
  await request(page, 'ingredients/recognize-image', () =>
    page
      .locator('input[type=file]')
      .setInputFiles(
        '../ios/MurphyCookbook/Resources/Assets.xcassets/PhonePhotos/tomato.imageset/tomato.jpg',
      ),
  );
  await expect(page.locator('.chat-composer')).toContainText(/番茄|西红柿/);
  if (await page.locator('.cc-review').isVisible()) await page.locator('.cc-review').click();
  await click(page, '听写');
  await expect(page.getByRole('textbox', { name: '问问墨菲' })).toHaveValue(/蛋/);
  await capture(page, 'Chinese-Chat');
  await request(page, 'chat/stream', () => click(page, '发送'));
  await expect(page.locator('.card:visible strong').first()).toHaveText(/[\u4e00-\u9fff]/);
  await page.locator('.card:visible').first().scrollIntoViewIfNeeded();
  await capture(page, 'Chinese-Recommendations');
});
test('both approved videos play in the deployed recipe dialog', async ({ page }) => {
  // Seed only the temporary browser's cookbook to avoid relying on a random model title.
  const titles = ['番茄炒蛋', '凉拌手撕鸡'];
  await page.goto('./#cookbooks');
  await page.evaluate(
    (names) =>
      localStorage.setItem(
        'murphy.web.saved',
        JSON.stringify(
          names.map((name, i) => ({
            id: 'video-check-' + i,
            name,
            minutes: 15,
            avoid: [],
            ingredients: [{ name: i ? 'Chicken' : 'Egg', quantity: '1' }],
            steps: [{ title: 'Review', description: 'Check with a grown-up.' }],
          })),
        ),
      ),
    titles,
  );
  await page.reload();
  for (const name of titles) {
    await page.locator('.card:visible').filter({ hasText: name }).click();
    await request(page, 'recipe-videos/match', () => click(page, 'Watch video'));
    const video = page.locator('video');
    await expect(video).toHaveAttribute('src', /^https:\/\/lilicoconut\.me\/videos\//);
    await video.evaluate(async (v: HTMLVideoElement) => {
      v.muted = true;
      await v.play();
    });
    await expect.poll(() => video.evaluate((v: HTMLVideoElement) => v.currentTime)).toBeGreaterThan(0.5);
    await video.evaluate((v: HTMLVideoElement) => v.pause());
    await click(page, 'Close');
  }
});

test('deployed catalog, meal filters and read-aloud controls', async ({ page }) => {
  await page.goto('./');
  await page.waitForFunction(() => !!navigator.serviceWorker.controller);
  await page.setViewportSize({ width: 1488, height: 1080 });
  await capture(page, 'Home');
  const shelf = page.locator('.shelf').last();
  const dishes = shelf.locator('.card');
  await expect(dishes).toHaveCount(30);
  // Bring lazy images into view before asking the browser to decode them.
  for (const photo of await dishes.locator('img').all()) {
    await photo.scrollIntoViewIfNeeded();
    await photo.evaluate((image: HTMLImageElement) => image.decode());
  }
  let total = 0;
  for (const meal of ['Breakfast', 'Lunch', 'Dinner', 'Desserts', 'Drinks', 'Snacks']) {
    await click(page, meal);
    await expect(shelf.getByRole('button', { name: meal, exact: true })).toHaveAttribute(
      'aria-pressed',
      'true',
    );
    expect(await dishes.count()).toBeGreaterThan(0);
    total += await dishes.count();
  }
  expect(total).toBe(30);
  await click(page, 'All');
  await click(page, 'My kitchen');
  await page.getByRole('checkbox').check();
  await click(page, 'Done');
  await page.evaluate(() => {
    const play = HTMLMediaElement.prototype.play;
    HTMLMediaElement.prototype.play = async function () {
      await play.call(this);
      if (this instanceof HTMLAudioElement && this.src.startsWith('blob:')) {
        document.body.dataset.narration = String(Number(document.body.dataset.narration ?? 0) + 1);
        this.addEventListener('pause', () => {
          document.body.dataset.stopped = document.body.dataset.narration;
        }, { once: true });
      }
    };
  });
  await page.locator('.shelf .card').filter({ hasText: 'Creamy Tomato Chicken Pasta' }).last().click();
  const auto = await request(page, 'chat/speech', () => click(page, 'Start cooking'));
  expect(auto.request().postDataJSON().text).toMatch(/Grown-up · Halve the tomatoes/);
  expect(auto.headers()['content-type']).toContain('audio/mpeg');
  await expect(page.locator('body')).toHaveAttribute('data-narration', '1');
  await expect(page.getByText('A grown-up is here')).toHaveCount(0);
  const manual = await request(page, 'chat/speech', () => click(page, 'Read step aloud'));
  expect(manual.request().postDataJSON().text).toMatch(/Get ready/);
  expect((await manual.body()).length).toBeGreaterThan(100);
  await expect(page.locator('body')).toHaveAttribute('data-narration', '2');
  await click(page, 'Pause');
  await expect(page.locator('body')).toHaveAttribute('data-stopped', '2');
  await page.getByRole('link', { name: 'Chat', exact: true }).click();
  await expect(page.getByRole('textbox', { name: 'Ask Murphy' })).toBeVisible();
});

test('live Mastra reuses the bundled broccoli chicken rice bowl', async ({ page }) => {
  await page.goto('./');
  await page.getByRole('link', { name: 'Chat', exact: true }).click();
  await page
    .getByRole('textbox', { name: 'Ask Murphy' })
    .fill('I have broccoli, chicken and rice. Recommend one matching dish.');
  const result = await request(page, 'chat/stream', () => click(page, 'Send'));
  const stream = await result.text();
  expect(stream).toContain('murphy.riceDish');
  expect(stream).toContain('"code":"matched"');
  const summary = page.locator('.reply-activity > button');
  await expect(summary).toContainText('Completed in');
  await summary.click();
  await expect(page.locator('.reply-activity ol')).toContainText('Loaded 30 recipes');
  await expect(page.locator('.reply-activity ol')).toContainText('Found Broccoli Chicken Rice Bowls');
  await capture(page, 'Web-timeline');
  await summary.click();
  await page.locator('.chat-cards .card').filter({ hasText: 'Broccoli Chicken Rice Bowls' }).click();
  await click(page, 'Start cooking');
  await expect(page.locator('.step-story .adult')).toContainText('Cut the broccoli');
  await click(page, 'Next step');
  await expect(page.locator('.step-story .adult')).toContainText('Steam the broccoli');
  await capture(page, 'Catalog-steps');
});
