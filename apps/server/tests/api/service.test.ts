import test from 'node:test';
import assert from 'node:assert/strict';
import {
  extractIngredientsFromFilename,
  parseIngredientJson,
  parseTextToIngredients,
} from '../../service.js';
import {
  getLocalSeasonalIngredientSuggestions,
  seasonalIngredientCacheSize,
} from '../../seasonalIngredients.js';
import { generatedHomeRecipeCatalog, recipeCatalog } from '../../data.js';

test('parseTextToIngredients extracts ingredient tokens from chinese text', () => {
  const ingredients = parseTextToIngredients('两个鸡蛋 一个番茄 半根黄瓜');

  assert.equal(ingredients.length, 3);
  assert.equal(ingredients[0].name, '鸡蛋');
  assert.equal(ingredients[1].name, '番茄');
  assert.equal(ingredients[2].name, '黄瓜');
});

test('parseTextToIngredients maps pinyin input to one best vegetable meat or fruit candidate', () => {
  const ingredients = parseTextToIngredients('ji dan fan qie yu hong luo bo ping guo ji rou');
  const names = ingredients.map((item) => item.name);

  assert.deepEqual(names, ['番茄', '红萝卜', '苹果', '鸡肉']);
});

test('extractIngredientsFromFilename reads ingredient hints from uploaded image filename', () => {
  const ingredients = extractIngredientsFromFilename('今天晚餐-番茄-鸡蛋.jpg');

  assert.ok(ingredients.some((item) => item.name === '番茄'));
  assert.ok(ingredients.some((item) => item.name === '鸡蛋'));
});

test('getLocalSeasonalIngredientSuggestions returns three items from local seasonal cache', () => {
  const suggestions = getLocalSeasonalIngredientSuggestions(7, 3);

  assert.equal(seasonalIngredientCacheSize, 300);
  assert.equal(suggestions.length, 3);
  assert.ok(suggestions.every((item) => item.name && item.reason));
});

test('local home recipe catalog provides 50 generated common recipes', () => {
  assert.equal(generatedHomeRecipeCatalog.length, 50);
  assert.ok(recipeCatalog.length >= 50);
  assert.ok(recipeCatalog.some((recipe) => recipe.name === '番茄炒鸡蛋'));
  assert.ok(recipeCatalog.some((recipe) => recipe.name === '草莓奶昔'));
  assert.ok(recipeCatalog.some((recipe) => recipe.name === '凉拌手撕鸡'));
});

test('generated local recipes follow model prompt output constraints', () => {
  for (const recipe of generatedHomeRecipeCatalog) {
    assert.equal(recipe.fitReasons.length, 0);
    assert.equal(recipe.extraIngredients.length, 0);
    assert.ok(recipe.steps.length >= 4);
    assert.ok(recipe.steps.length <= 8);
    assert.equal(recipe.steps.at(-1)?.expectedResult, `完成${recipe.name}`);

    const ingredientNames = recipe.ingredients.map((item) => item.name);
    for (const step of recipe.steps) {
      assert.ok(step.title);
      assert.match(step.description, /^本步骤食材：.+；操作：.+/);
      assert.ok(step.tip);
      assert.ok(step.childAction);
      assert.ok(step.parentAction);
      assert.ok(step.expectedResult);
      assert.ok(['low', 'medium', 'high'].includes(step.riskLevel));
      assert.equal(typeof step.requiresParentAssist, 'boolean');

      for (const forbidden of ['盐', '油', '糖', '葱', '姜', '蒜', '酱油', '面粉']) {
        if (!ingredientNames.some((name) => name.includes(forbidden))) {
          assert.equal(step.description.includes(forbidden), false);
        }
      }
    }
  }
});

test('parseIngredientJson converts LLM json output to ingredient items', () => {
  const ingredients = parseIngredientJson(
    '{"ingredients":[{"name":"鸡蛋","quantity":"2个"},{"name":"番茄","quantity":"1个"}]}',
    'manual',
  );

  assert.equal(ingredients.length, 2);
  assert.equal(ingredients[0].name, '鸡蛋');
  assert.equal(ingredients[0].quantity, '2个');
});
