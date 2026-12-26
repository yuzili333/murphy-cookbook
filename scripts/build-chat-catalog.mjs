// Build from the same Swift export as the offline client. No user data or image bytes.
import fs from 'node:fs';
import assert from 'node:assert/strict';

const { dishes } = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const resources = 'apps/ios/MurphyCookbook/Resources';
const strings = fs.readFileSync(resources + '/zh-Hans.lproj/Localizable.strings', 'utf8');
const chinese = new Map(
  [...strings.matchAll(/^("(?:[^"\\]|\\.)*") = ("(?:[^"\\]|\\.)*");/gm)].map(([, key, value]) => [
    JSON.parse(key),
    JSON.parse(value),
  ]),
);
const aliases = {
  pastaDish: '番茄鸡肉意面',
  saladDish: '牛油果鸡肉沙拉',
  eggsDish: '土豆炒蛋',
  bagelDish: '三文鱼贝果',
  riceDish: '西兰花鸡肉盖饭',
  sandwichDish: '黄瓜三明治',
  yogurt: '莓果酸奶',
  bananaOats: '香蕉燕麦粥',
  berryToast: '草莓芝士吐司',
  eggTacos: '鸡蛋塔可',
  beanBowl: '黑豆饭',
  pinwheels: '彩虹蔬菜卷',
  peaPasta: '青豆意面',
  beanSoup: '番茄白豆汤',
  salmonTacos: '三文鱼塔可',
  spinachMelt: '菠菜芝士饼',
  tofuRice: '香煎豆腐盖饭',
  sweetBoat: '烤红薯船',
  appleDip: '苹果酸奶蘸酱',
  cucumberCoins: '黄瓜片',
  oatBites: '燕麦能量球',
  cornSalsa: '牛油果玉米莎莎',
  celeryBoats: '芹菜葡萄干小船',
  cocoaCream: '巧克力香蕉冰淇淋',
  berryBark: '冻酸奶片',
  appleCrisp: '烤苹果酥',
  mangoChia: '芒果奇亚籽布丁',
  pinkShake: '草莓香蕉奶昔',
  mintWater: '黄瓜薄荷水',
  sunshine: '芒果橙汁',
};
const photos = new Set(
  ['PhonePhotos', 'StepPhotos'].flatMap((dir) => fs.readdirSync(resources + '/Assets.xcassets/' + dir)),
);
const catalog = dishes.map((d) => {
  assert.ok(chinese.get(d.name) && aliases[d.id], d.name);
  assert.ok(
    [d.id, ...d.steps.map((s) => s.image)].every((id) => photos.has(id + '.imageset')),
    d.id,
  );
  return {
    id: 'murphy.' + d.id,
    name: d.name,
    zh: chinese.get(d.name),
    alias: aliases[d.id],
    meal: d.meal,
    minutes: d.minutes,
    servings: 2,
    difficulty: d.steps.filter((s) => s.parentAction).length > 1 ? 'medium' : 'easy',
    allergens: d.avoid,
    tools: d.tools,
    ingredients: d.ingredients.map((i) => [i.name, i.quantity]),
    steps: d.steps.map((s) => s.title),
    cover: true,
    stepPhotos: d.steps.length,
  };
});
assert.equal(new Set(catalog.map((d) => d.id)).size, dishes.length);
fs.writeFileSync(
  'apps/server/mastra/catalog.json',
  '[\n' + catalog.map((d) => '  ' + JSON.stringify(d)).join(',\n') + '\n]\n',
);
