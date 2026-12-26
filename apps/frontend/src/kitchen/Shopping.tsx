import { useState } from 'react';
import { Basket, CheckCircle, Circle, Export, Plus, Trash } from '@phosphor-icons/react';
import { foodID, useStored, type Dish, type Translate } from './data';
import { Modal } from './UI';
import './shopping.css';

const fractions: Record<string, number> = {
  '⅛': 1 / 8,
  '⅙': 1 / 6,
  '¼': 1 / 4,
  '⅓': 1 / 3,
  '⅜': 3 / 8,
  '½': 1 / 2,
  '⅝': 5 / 8,
  '⅔': 2 / 3,
  '¾': 3 / 4,
  '⅚': 5 / 6,
  '⅞': 7 / 8,
};
const units = new Map(
  Object.entries({
    cup: '杯',
    tbsp: '汤匙',
    tsp: '茶匙',
    oz: '盎司',
    slice: '片',
    handful: '把',
    g: '克',
    kg: '千克',
    ml: '毫升',
    l: '升',
  }),
);
const aliases = new Map([...units].map(([en, zh]) => [zh, en]));
for (const word of ['cup', 'slice', 'handful']) aliases.set(word + 's', word);

type Amount = { value: number; unit: string } | { text: string };
type Item = { key: string; name: string; amount: Amount; checked: boolean };

// Leave instructions and ranges intact. Only combine matching units.
function amount(raw: string, scale: number): Amount {
  const text = raw.trim();
  const parts =
    /^(?:(\d+)(?:\s+|(?=[⅛⅙¼⅓⅜½⅝⅔¾⅚⅞])))?(\d+\/\d+|[⅛⅙¼⅓⅜½⅝⅔¾⅚⅞]|\d+(?:\.\d+)?)\s*(\p{L}*)$/u.exec(text);
  if (!parts) return { text };
  const [, whole, number, suffix] = parts;
  const [top, bottom] = number.split('/');
  if (whole && !bottom && !fractions[number]) return { text };
  const value = (Number(whole || 0) + (fractions[number] ?? Number(top) / Number(bottom ?? 1))) * scale;
  const unit = suffix.toLowerCase();
  return Number.isFinite(value) ? { value, unit: aliases.get(unit) ?? unit } : { text };
}

function format(a: Amount, t: Translate) {
  if ('text' in a) return t(a.text);
  const { value, unit } = a;
  const whole = Math.floor(value);
  const glyph = Object.keys(fractions).find((key) => Math.abs(value - whole - fractions[key]) < 1e-6);
  const numeric = glyph ? String(whole || '') + glyph : String(Number(value.toFixed(6)));
  if (!unit) return numeric;
  const suffix = value > 1 && aliases.has(unit + 's') ? unit + 's' : unit;
  const zh = units.get(unit);
  return numeric + t(' ' + suffix, zh ?? ' ' + suffix);
}

export function scaledQuantity(text: string, scale: number, t: Translate) {
  return format(amount(text, scale), t);
}

export function useShopping() {
  const [items, set] = useStored<Item[]>('murphy.web.shopping', []);
  function add(rows: Dish['ingredients'], scale = 1) {
    set((prev) => {
      const next = new Map(prev.map((item) => [item.key, item]));
      for (const row of rows) {
        const name = row.name.trim();
        if (!name) continue;
        const a = amount(row.quantity, scale);
        const key = JSON.stringify([name.toLowerCase(), 'text' in a ? ['text', a.text] : ['unit', a.unit]]);
        const old = next.get(key);
        if (old && 'value' in old.amount && 'value' in a) a.value += old.amount.value;
        next.set(key, { key, name: old?.name ?? name, amount: a, checked: false });
      }
      return Array.from(next.values());
    });
  }
  function addDish(d: Dish, servings = d.servings || 2) {
    const extras = (d.remote?.extraIngredients ?? []).filter(
      (name) => !d.ingredients.some((i) => i.name.trim().toLowerCase() === name.trim().toLowerCase()),
    );
    add([...d.ingredients, ...extras.map((name) => ({ name, quantity: '' }))], servings / (d.servings || 2));
  }
  return {
    items,
    addDish,
    addItem: (name: string, quantity: string) => add([{ name, quantity }]),
    toggle: (key: string) =>
      set((prev) => prev.map((i) => (i.key === key ? { ...i, checked: !i.checked } : i))),
    remove: (key: string) => set((prev) => prev.filter((i) => i.key !== key)),
  };
}

function aisle(name: string) {
  const label = name.toLowerCase();
  if (/coconut milk|peanut butter|tortilla chips|pesto|椰奶|花生酱/.test(label)) return 'Pantry';
  if (/cream|cheese|butter|ricotta|feta|cheddar|鸡蛋|奶酪|奶油|黄油|牛奶|酸奶/.test(label))
    return 'Dairy & eggs';
  if (/bagel|tortilla|面包|贝果/.test(label)) return 'Bakery';
  if (/beef|pork|shrimp|fish|鸡肉|牛肉|猪肉|虾|鱼|豆腐/.test(label)) return 'Protein';
  if (
    /dill|basil|mint|onion|greens|cabbage|garlic|lettuce|mushroom|番茄|西红柿|蔬菜|洋葱|生菜|蘑菇|白菜/.test(
      label,
    )
  )
    return 'Produce';
  switch (foodID(name)) {
    case 'milk':
    case 'plainYogurt':
    case 'egg':
    case 'parmesan':
      return 'Dairy & eggs';
    case 'chicken':
    case 'tofu':
    case 'salmon':
      return 'Protein';
    case 'bread':
    case 'tortilla':
      return 'Bakery';
    case 'beans':
    case 'oats':
    case 'rice':
    case 'pasta':
    case undefined:
      return 'Pantry';
    default:
      return 'Produce';
  }
}

export function Shopping({ list, t }: { list: ReturnType<typeof useShopping>; t: Translate }) {
  const [adding, setAdding] = useState(false);
  const [name, setName] = useState('');
  const [quantity, setQuantity] = useState('');
  const [copied, setCopied] = useState(false);
  const [manual, showManual] = useState(false);
  const title = t('Shopping list', '购物清单');
  const groups = new Map<string, Item[]>();
  for (const item of list.items) {
    const group = aisle(item.name);
    if (!groups.has(group)) groups.set(group, []);
    groups.get(group)!.push(item);
  }
  const sections = [...groups.keys()].sort();
  const text = [
    title,
    ...sections.map((group) =>
      [
        t(group),
        ...groups
          .get(group)!
          .map((i) => [i.checked ? '☑' : '☐', t(i.name), format(i.amount, t)].join(' ').trim()),
      ].join('\n'),
    ),
  ].join('\n\n');
  async function share() {
    if (navigator.share) {
      try {
        await navigator.share({ title, text });
        return;
      } catch (error) {
        if (error instanceof DOMException && error.name === 'AbortError') return;
      }
    }
    try {
      await navigator.clipboard.writeText(text);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 2200);
    } catch {
      showManual(true);
    }
  }

  return (
    <section className="shopping-list">
      <div className="between">
        <h2>{title}</h2>
        <div className="row">
          <button
            className="circle"
            disabled={!list.items.length}
            onClick={share}
            aria-label={t('Share list', '分享清单')}
          >
            <Export size={24} />
          </button>
          <button
            className="circle shopping-plus"
            onClick={() => {
              setName('');
              setQuantity('');
              setAdding(true);
            }}
            aria-label={t('Add item', '添加食材')}
          >
            <Plus size={24} />
          </button>
        </div>
      </div>
      {copied && <p role="status">{t('List copied', '清单已复制')}</p>}
      {!sections.length && (
        <div className="empty">
          <Basket weight="duotone" />
          <h3>{t('Your list is empty', '清单还是空的')}</h3>
          <p>
            {t(
              'Add ingredients from a recipe or tap + to enter an item.',
              '从菜谱添加食材，也可以点加号手动添加。',
            )}
          </p>
        </div>
      )}
      {sections.map((group) => (
        <section key={group}>
          <h3>{t(group)}</h3>
          {groups.get(group)!.map((item) => (
            <div className="shopping-item" key={item.key}>
              <button aria-pressed={item.checked} onClick={() => list.toggle(item.key)}>
                {item.checked ? <CheckCircle size={26} weight="fill" /> : <Circle size={26} />}
                <span>{t(item.name)}</span>
                <small>{format(item.amount, t)}</small>
              </button>
              <button aria-label={t('Delete ', '删除') + t(item.name)} onClick={() => list.remove(item.key)}>
                <Trash weight="duotone" size={21} />
              </button>
            </div>
          ))}
        </section>
      ))}
      {adding && (
        <Modal label={t('Add item', '添加食材')} close={() => setAdding(false)}>
          <form
            className="inside shopping-form"
            onSubmit={(e) => {
              e.preventDefault();
              if (!name.trim()) return;
              list.addItem(name, quantity);
              setAdding(false);
            }}
          >
            <h2>{t('Add item', '添加食材')}</h2>
            <label>
              {t('Ingredient', '食材名称')}
              <input
                required
                autoFocus
                value={name}
                maxLength={100}
                onChange={(e) => setName(e.target.value)}
              />
            </label>
            <label>
              {t('Amount (optional)', '用量（可选）')}
              <input value={quantity} maxLength={80} onChange={(e) => setQuantity(e.target.value)} />
            </label>
            <button className="primary" disabled={!name.trim()}>
              {t('Add', '添加')}
            </button>
          </form>
        </Modal>
      )}
      {manual && (
        <Modal label={title} close={() => showManual(false)}>
          <div className="inside shopping-form">
            <h2>{title}</h2>
            <label>
              {t('Select and copy your list', '选择并复制清单')}
              <textarea readOnly value={text} rows={10} onFocus={(e) => e.target.select()} />
            </label>
          </div>
        </Modal>
      )}
    </section>
  );
}
