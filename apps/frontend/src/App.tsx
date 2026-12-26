import { useEffect, useState, useRef } from 'react';
import {
  ArrowRight,
  Medal,
  BookOpen,
  WifiSlash,
  Clock,
  Heart,
  ShoppingBag,
  ForkKnife,
} from '@phosphor-icons/react';
import {
  allowed,
  dishes,
  exclusions,
  profile,
  itemFor,
  remember,
  translate,
  useStored,
  type Dish,
  type Locale,
  type Progress,
} from './kitchen/data';
import { Cards, Modal, type Actions } from './kitchen/UI';
import { Recipe } from './kitchen/Recipe';
import { ReplyActivity, advance, startActivity, type Activity } from './kitchen/ReplyActivity';
import { Chat } from './kitchen/Chat';
import { Home, Header } from './kitchen/Home';
import { useShopping, Shopping } from './kitchen/Shopping';
import { streamGeneratedRecipeDetail } from './lib/api';
import type { RecipeDetail } from './types';
import { stopSpeaking } from './lib/speech';

const tabs = [
  ['Saved', '收藏', Heart],
  ['Cooked', '做过的菜', ForkKnife],
  ['History', '历史记录', Clock],
  ['Shopping', '购物清单', ShoppingBag],
  ['Awards', '勋章', Medal],
] as const;
function getTab(): 'home' | 'chat' | 'cookbooks' {
  if (location.hash === '#chat' || location.hash === '#search') return 'chat';
  return location.hash === '#cookbooks' ? 'cookbooks' : 'home';
}
const localeKey = 'murphy-cookbook.locale.v1';
function initialLocale(): Locale {
  try {
    const saved = localStorage.getItem(localeKey);
    if (saved === 'en' || saved === 'zh') return saved;
  } catch {
    /* private window */
  }
  return navigator.language.startsWith('zh') ? 'zh' : 'en';
}
export default function App() {
  const [locale, setLocale] = useState<Locale>(initialLocale);
  const [tab, setTab] = useState(getTab);
  const [sub, setSub] = useState(0);
  const [settings, setSettings] = useState(false);
  const [current, setCurrent] = useState<Dish>();
  const shopping = useShopping();
  const [ask, setAsk] = useState<Dish>();
  const [autoStart, start] = useState(false);
  const [pending, setPending] = useState<{
    dish: Dish;
    mode: 'open' | 'save' | 'cook';
    failed?: boolean;
    activity?: Activity;
  }>();
  const detail = useRef<AbortController | null>(null);
  const cache = useRef(new Map<string, Dish>());
  useEffect(() => () => detail.current?.abort(), []);
  const [online, setOnline] = useState(navigator.onLine);
  const [storageError, setStorageError] = useState(false);
  const [saved, setSaved] = useStored<Dish[]>('murphy.web.saved', []);
  const [cooked, setCooked] = useStored<Dish[]>('murphy.web.cooked', []);
  const [history, setHistory] = useStored<Dish[]>('murphy.web.recent', []);
  const [avoid, setAvoid] = useStored<string[]>('murphy.web.avoid', []);
  const [progress, setProgress] = useStored<Progress | null>('murphy.web.active', null);
  const [read, setRead] = useStored('murphy.web.read', false);
  const [total, setTotal] = useStored('murphy.web.total', 0);
  const [ratings, setRatings] = useStored<Record<string, boolean>>('murphy.web.ratings', {});
  const t = translate(locale);
  useEffect(() => {
    document.documentElement.lang = locale === 'zh' ? 'zh-CN' : 'en';
    try {
      localStorage.setItem(localeKey, locale);
    } catch {
      setStorageError(true);
    }
  }, [locale]);
  useEffect(() => {
    const switchTab = () => {
      setTab(getTab());
      detail.current?.abort();
      setPending(undefined);
      stopSpeaking();
      setCurrent(undefined);
      window.scrollTo(0, 0);
    };
    const network = () => setOnline(navigator.onLine);
    const warn = () => setStorageError(true);
    window.addEventListener('hashchange', switchTab);
    window.addEventListener('online', network);
    window.addEventListener('offline', network);
    window.addEventListener('storage-full', warn);
    return () => {
      window.removeEventListener('hashchange', switchTab);
      window.removeEventListener('online', network);
      window.removeEventListener('offline', network);
      window.removeEventListener('storage-full', warn);
    };
  }, []);
  async function resolveDish(dish: Dish, mode: 'open' | 'save' | 'cook' = 'open') {
    const existing = saved.find((d) => d.id === dish.id);
    if (mode === 'save' && existing) {
      setSaved((list) => list.filter((d) => d.id !== dish.id));
      return;
    }
    if (!allowed(dish, avoid)) return;
    let d = existing ?? cache.current.get(dish.id) ?? dish;
    if (d.remote && !d.steps.length) {
      detail.current?.abort();
      const request = new AbortController();
      detail.current = request;
      let activity = startActivity(t('Preparing directions…', '正在准备步骤…'));
      setPending({ dish, mode, activity });
      try {
        const remote = d.remote;
        await streamGeneratedRecipeDetail(
          {
            recipe: remote,
            profileId: 'kitchen',
            profile: profile(avoid),
            ingredients: d.ingredients.map((item, index) => ({
              ...itemFor(item.name, index),
              quantity: item.quantity,
            })),
            locale,
            pinyinMode: false,
            signal: request.signal,
          },
          (event) => {
            if (request.signal.aborted) return;
            if (event.type === 'error') throw new Error();
            if (event.type === 'status') {
              activity = advance(activity, event);
              setPending({ dish, mode, activity });
            }
            if (event.type === 'card' && event.cardType === 'recipe-detail') {
              const data = event.props.data as RecipeDetail;
              if (data.steps?.length)
                d = { ...d, steps: data.steps, ingredients: data.ingredients, warnings: data.riskAlerts };
            }
          },
        );
        if (request.signal.aborted) return;
        if (!d.steps.length || !allowed(d, avoid)) throw new Error();
        cache.current.set(d.id, d);
        setPending(undefined);
      } catch {
        if (!request.signal.aborted) setPending({ dish, mode, failed: true });
        return;
      }
    }
    if (mode === 'save') {
      setSaved((list) => remember(list, d));
      return;
    }
    start(mode === 'cook');
    setCurrent(d);
    setHistory((h) => remember(h, d));
  }
  const open = (dish: Dish) => void resolveDish(dish);
  const actions: Actions = { t, saved, open, toggle: (d) => void resolveDish(d, 'save') };
  const available = dishes.filter((d) => allowed(d, avoid));
  const picks = available.filter((d) => ratings[d.id] !== false);
  const pool = picks.length ? picks : available;
  const books = [saved, cooked, history][sub]?.filter((d) => allowed(d, avoid));

  const close = () => {
    stopSpeaking();
    setCurrent(undefined);
  };
  const resume = progress && allowed(progress.dish, avoid) ? progress : null;
  return (
    <>
      <Header tab={tab} locale={locale} setLocale={setLocale} settings={() => setSettings(true)} />
      <main className={'wrap view-' + tab}>
        {storageError && (
          <p role="alert">
            {t(
              'Storage unavailable. Changes will only last in this tab.',
              '存储不可用，更改仅在本标签页生效。',
            )}
          </p>
        )}
        {!online && (
          <p className="notice">
            <WifiSlash />
            {t('Offline cookbook', '离线食谱集')}
          </p>
        )}
        {tab !== 'chat' && resume && (
          <button className="resume between" onClick={() => open(resume.dish)}>
            <span>
              {t('Continue cooking', '继续烹饪')} · {t(resume.dish.name)}
            </span>
            <ArrowRight />
          </button>
        )}
        <div hidden={tab !== 'home'}>
          <Home
            actions={actions}
            pool={pool}
            available={available}
            active={tab === 'home' && !settings && !current && !pending}
          />
        </div>
        <Chat
          active={tab === 'chat'}
          {...{ locale, avoid, online, available, actions, ask, shopping }}
          cook={(d) => void resolveDish(d, 'cook')}
          clearAsk={() => setAsk(undefined)}
        />
        {tab === 'cookbooks' && (
          <section className="page library3">
            <h1>{t('Murphy’s Cookbook', '墨菲的食谱集')}</h1>
            <div className="chips">
              {tabs.map(([en, zh, Icon], i) => (
                <button key={en} aria-pressed={sub === i} onClick={() => setSub(i)}>
                  <Icon weight={sub === i ? 'fill' : 'duotone'} />
                  {t(en, zh)}
                </button>
              ))}
            </div>
            {sub === 3 ? (
              <Shopping t={t} list={shopping} />
            ) : sub === 4 ? (
              <div className="empty">
                <Medal weight="duotone" />
                <h2>
                  {total ? t('My first recipe', '我的第一道菜') : t('Cook your first recipe', '完成第一道菜')}
                </h2>
                <p>
                  {total} {t('recipes completed', '次烹饪完成')}
                </p>
              </div>
            ) : books.length ? (
              <Cards list={books} actions={actions} />
            ) : (
              <div className="empty">
                <BookOpen />
                <h2>
                  {
                    [
                      t('Tap a heart to save your first recipe.', '点爱心收藏第一道菜。'),
                      t('Your finished recipes will appear here.', '完成的食谱将显示在这里。'),
                      t('Recently viewed recipes will appear here.', '最近浏览的食谱将显示在这里。'),
                    ][sub]
                  }
                </h2>
                <a className="primary" href="#chat">
                  {t('Explore recipes', '探索食谱')}
                </a>
              </div>
            )}
          </section>
        )}
      </main>
      {settings && (
        <Modal label={t('My kitchen', '我的厨房')} close={() => setSettings(false)}>
          <div className="inside">
            <h2>{t('My kitchen', '我的厨房')}</h2>
            <h3>{t('Anything to avoid?', '有哪些食材要避开？')}</h3>
            <p>
              {t(
                'Check every label with a grown-up. Recipes can’t account for substitutions or cross-contact.',
                '和大人一起核对食品标签，留意替代品和交叉接触。',
              )}
            </p>
            <div className="chips">
              {exclusions.map((a) => (
                <button
                  key={a}
                  aria-pressed={avoid.includes(a)}
                  onClick={() =>
                    setAvoid((old) => (old.includes(a) ? old.filter((v) => v !== a) : [...old, a]))
                  }
                >
                  {t(a)}
                </button>
              ))}
            </div>
            <label className="row">
              <input type="checkbox" checked={read} onChange={() => setRead(!read)} />
              {t('Read steps aloud', '自动朗读步骤')}
            </label>
            <button className="primary" onClick={() => setSettings(false)}>
              {t('Done', '完成')}
            </button>
          </div>
        </Modal>
      )}
      {pending && (
        <Modal
          label={t('Directions', '步骤')}
          close={() => {
            detail.current?.abort();
            setPending(undefined);
          }}
        >
          <div className="inside">
            <h2>{t(pending.dish.name)}</h2>
            {pending.failed ? (
              <>
                <p role="alert">
                  {t('Could not load this recipe. Reconnect and retry.', '无法加载菜谱，请联网重试。')}
                </p>
                <button className="primary" onClick={() => void resolveDish(pending.dish, pending.mode)}>
                  {t('Try again', '重试')}
                </button>
              </>
            ) : (
              pending.activity && <ReplyActivity t={t} activity={pending.activity} />
            )}
          </div>
        </Modal>
      )}
      {current && (
        <Recipe
          key={current.id}
          shopping={shopping}
          autoStart={autoStart}
          ask={(dish) => {
            close();
            setAsk(dish);
            location.hash = 'chat';
          }}
          dish={current}
          {...{ actions, locale, avoid, online, progress, setProgress, read, close }}
          finish={() => {
            setCooked((list) => remember(list, current));
            setTotal((n) => n + 1);
            setProgress(null);
          }}
          rate={(liked) => setRatings((prev) => ({ ...prev, [current.id]: liked }))}
        />
      )}
    </>
  );
}
