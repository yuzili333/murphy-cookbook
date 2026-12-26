import { useEffect, useState } from 'react';
import {
  ArrowRight,
  BookBookmark,
  CaretLeft,
  CaretRight,
  ChatCircleDots,
  GlobeSimple,
  HouseLine,
  SlidersHorizontal,
} from '@phosphor-icons/react';
import { dishPhoto, meals, translate, type Dish, type Locale } from './data';
import { Cards, Facts, Logo, Save, Shelf, type Actions } from './UI';
import { slideStyle, useSwipe } from './useSwipe';
import './home.css';

const navigation = [
  ['home', 'Home', '首页', HouseLine],
  ['chat', 'Chat', 'Chat', ChatCircleDots],
  ['cookbooks', 'Cookbooks', '菜谱本', BookBookmark],
] as const;

type HeaderProps = {
  tab: 'home' | 'chat' | 'cookbooks';
  locale: Locale;
  setLocale: (locale: Locale) => void;
  settings: () => void;
};

export function Header({ tab, locale, setLocale, settings }: HeaderProps) {
  const t = translate(locale);
  const [scrolled, setScrolled] = useState(window.scrollY > 48);
  useEffect(() => {
    const update = () => setScrolled(window.scrollY > 48);
    window.addEventListener('scroll', update, { passive: true });
    return () => window.removeEventListener('scroll', update);
  }, []);

  return (
    <header className="murphy-header" data-overlay={tab === 'home' && !scrolled}>
      <div className="wrap mast-row">
        <a href="#home" aria-label="Murphy’s Cookbook">
          <Logo />
        </a>
        <nav aria-label={t('Main navigation', '主导航')}>
          {navigation.map(([id, en, zh, Icon]) => (
            <a key={id} href={'#' + id} aria-current={tab === id ? 'page' : undefined}>
              <span className="tab-icon">
                <Icon aria-hidden weight={tab === id ? 'fill' : 'duotone'} />
              </span>
              {t(en, zh)}
            </a>
          ))}
        </nav>
        <div className="mast-tools">
          <button
            onClick={() => setLocale(locale === 'en' ? 'zh' : 'en')}
            aria-label={t('Switch to Chinese', '切换至英文')}
          >
            <GlobeSimple size={20} />
            {t('中文', 'EN')}
          </button>
          <button className="mast-settings" onClick={settings} aria-label={t('My kitchen', '我的厨房')}>
            <SlidersHorizontal size={23} />
          </button>
        </div>
      </div>
    </header>
  );
}

type HomeProps = { actions: Actions; pool: Dish[]; available: Dish[]; active: boolean };
const highlights = ['pastaDish', 'salmonTacos', 'tofuRice', 'saladDish', 'riceDish'];
const quickPicks = ['salmonTacos', 'tofuRice', 'eggsDish', 'riceDish'];
function prioritize(list: Dish[], ids: string[]) {
  const rank = (dish: Dish) => (ids.includes(dish.id) ? ids.indexOf(dish.id) : ids.length);
  return [...list].sort((a, b) => rank(a) - rank(b));
}

function Featured({ pool, actions, active }: Omit<HomeProps, 'available'>) {
  const { t, open } = actions;
  const [index, setIndex] = useState(0);
  const [paused, setPaused] = useState(false);
  const count = pool.length;
  const wrap = (i: number) => ((i % count) + count) % count;
  const current = wrap(index);
  const pick = pool[current];
  const advance = (delta: number) => {
    setPaused(true);
    setIndex((i) => i + delta);
  };
  const swipe = useSwipe(advance, count > 1, count > 1);
  // Keep the adjacent photos mounted across the last-to-first boundary.
  const radius = Math.floor(count / 2);
  const offsets = Array.from({ length: 2 * radius + 1 }, (_, i) => i - radius);

  useEffect(() => {
    if (!active || paused || count < 2) return;
    const motion = window.matchMedia('(prefers-reduced-motion: reduce)');
    let timer: number | undefined;
    const update = () => {
      window.clearInterval(timer);
      if (!motion.matches && !document.hidden && window.scrollY < 48) {
        timer = window.setInterval(() => setIndex((i) => i + 1), 6000);
      }
    };
    update();
    motion.addEventListener('change', update);
    document.addEventListener('visibilitychange', update);
    window.addEventListener('scroll', update, { passive: true });
    return () => {
      motion.removeEventListener('change', update);
      document.removeEventListener('visibilitychange', update);
      window.removeEventListener('scroll', update);
      window.clearInterval(timer);
    };
  }, [active, paused, count]);

  const hour = new Date().getHours();
  const kicker =
    hour >= 17 && pick.meal === 'Dinner' ? t('Dinner tonight', '今晚推荐') : t('Today’s pick', '今日推荐');
  return (
    <section
      className="hero"
      aria-label={t('Featured recipes', '精选食谱')}
      onFocusCapture={() => setPaused(true)}
      onPointerDownCapture={() => setPaused(true)}
      {...swipe}
    >
      {offsets.map((offset) => (
        <img
          key={index + offset}
          className={offset === 0 ? 'slide hero-photo' : 'slide'}
          style={slideStyle(offset)}
          src={dishPhoto(pool[wrap(index + offset)])}
          fetchPriority={offset === 0 ? 'high' : 'auto'}
          draggable={false}
          alt=""
        />
      ))}
      <div className="wrap hero-inner">
        <div className="feature-copy">
          <div className="feature-titles">
            {/* Reserve the tallest translation so a wrapped title never shifts the shelves. */}
            {pool.map((dish) => (
              <span className="feature-title" key={dish.id} aria-hidden="true">
                {t(dish.name)}
              </span>
            ))}
            <div>
              <p>{kicker}</p>
              <h1 className="feature-title">
                <button onClick={() => open(pick)}>
                  <span key={pick.id}>{t(pick.name)}</span>
                </button>
              </h1>
            </div>
          </div>
          <div className="feature-facts">
            <Facts dish={pick} t={t} />
            <button
              className="feature-open"
              onClick={() => open(pick)}
              aria-label={t('View recipe', '查看食谱')}
            >
              <span>{t('View recipe', '查看食谱')}</span>
              <ArrowRight weight="bold" />
            </button>
            <Save dish={pick} actions={actions} />
          </div>
        </div>
        {count > 1 && (
          <div className="feature-pages">
            <button onClick={() => advance(-1)} aria-label={t('Previous recipe', '上一道')}>
              <CaretLeft />
            </button>
            {pool.map((dish, page) => (
              <button
                key={dish.id}
                onClick={() => {
                  const delta = wrap(page - current);
                  advance(delta > radius ? delta - count : delta);
                }}
                aria-current={page === current ? 'true' : undefined}
                aria-label={t('Show ', '展示') + t(dish.name)}
              >
                <span />
              </button>
            ))}
            <button onClick={() => advance(1)} aria-label={t('Show me another', '换一道')}>
              <CaretRight />
            </button>
          </div>
        )}
      </div>
    </section>
  );
}

export function Home({ actions, pool, available, active }: HomeProps) {
  const { t } = actions;
  const [meal, setMeal] = useState('');
  const quick = prioritize(
    available.filter((d) => d.minutes <= 20),
    quickPicks,
  );
  const slides = prioritize(pool, highlights).slice(0, 5);
  return (
    <div className="home-feed">
      {slides.length ? (
        <Featured key={slides.map((d) => d.id).join(',')} pool={slides} actions={actions} active={active} />
      ) : (
        <p className="notice">{t('No matches. Review food exclusions.', '没有匹配的食谱，检查忌口设置。')}</p>
      )}
      <Shelf list={quick} actions={actions} title={t('Ready in 20 minutes', '20 分钟内做好')} />
      <section className="shelf">
        <h2>{t('Browse recipes', '浏览食谱')}</h2>
        <div className="chips">
          {['', ...meals].map((m) => (
            <button key={m} aria-pressed={meal === m} onClick={() => setMeal(m)}>
              {m ? t(m) : t('All', '全部')}
            </button>
          ))}
        </div>
        <Cards list={available.filter((d) => !meal || d.meal === meal)} actions={actions} />
      </section>
    </div>
  );
}
