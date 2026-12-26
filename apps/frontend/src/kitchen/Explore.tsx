import { useEffect, useState, useRef } from 'react';
import { Camera, Check, Mic, Search, X, Plus, Info } from 'lucide-react';
import {
  fetchIngredientKnowledge,
  parseIngredientText,
  uploadIngredientImage,
  streamRecommendations,
  streamGeneratedRecipeDetail,
} from '../lib/api';
import type { IngredientItem, RecipeDetail, RecommendationResponse } from '../types';
import {
  allowed,
  foodID,
  itemFor,
  pantry,
  photo,
  profile,
  translate,
  useStored,
  type Locale,
  type Dish,
} from './data';
import { Cards, Modal, type Actions } from './UI';

type Recognizer = {
  start: () => void;
  stop: () => void;
  lang: string;
  onresult: (event: { results: { transcript: string }[][] }) => void;
  onend: () => void;
  onerror: () => void;
};
const browser = window as Window & {
  SpeechRecognition?: new () => Recognizer;
  webkitSpeechRecognition?: new () => Recognizer;
};
const Voice = browser.SpeechRecognition ?? browser.webkitSpeechRecognition;

async function downsize(file: File) {
  const bitmap = await createImageBitmap(file);
  const scale = Math.min(1, 1280 / Math.max(bitmap.width, bitmap.height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(bitmap.width * scale);
  canvas.height = Math.round(bitmap.height * scale);
  canvas.getContext('2d')!.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  const blob = await new Promise<Blob | null>((done) => canvas.toBlob(done, 'image/jpeg', 0.84));
  if (!blob) throw new Error();
  return new File([blob], 'food.jpg', { type: 'image/jpeg' });
}
type Props = {
  visible: boolean;
  locale: Locale;
  online: boolean;
  avoid: string[];
  available: Dish[];
  actions: Actions;
  image?: File;
  scan: () => void;
  clearPhoto: () => void;
};
export function Explore({
  visible,
  locale,
  online,
  avoid,
  available,
  actions,
  image,
  scan,
  clearPhoto,
}: Props) {
  const { t } = actions;
  const [q, query] = useState('');
  const [selected, setSelected] = useState<IngredientItem[]>([]);
  const [last, setLast] = useStored<IngredientItem[]>('murphy.web.last', []);
  const [quick, setQuick] = useState(false);
  const [busy, setBusy] = useState('');
  const [error, setError] = useState('');
  const [local, setLocal] = useState(false);
  const [results, setResults] = useState<Dish[] | null>(null);
  const [fact, setFact] = useState('');
  const [speech, setSpeech] = useState<Recognizer>();
  const controller = useRef<AbortController | null>(null);
  const retry = useRef<(() => void) | null>(null);
  const [expanded, setExpanded] = useState(false);
  const text = q.trim().toLowerCase();
  const match = (name: string) => [name, translate('zh')(name)].some((s) => s.toLowerCase().includes(text));
  const ingredients = pantry.filter((p) => match(p.name) || match(p.id));
  const filtered = available.filter((d) => !quick || d.minutes <= 15);
  const matches = filtered.filter((d) => match(d.name) || d.ingredients.some((i) => match(i.name)));
  function stop() {
    controller.current?.abort();
    controller.current = null;
    setBusy('');
  }
  function reset() {
    stop();
    setError('');
    setResults(null);
    retry.current = null;
  }
  useEffect(() => {
    reset();
    setLocal(false);
    return () => controller.current?.abort();
  }, [locale, avoid, online]);
  function add(items: IngredientItem[]) {
    reset();
    const merged = [...new Map([...selected, ...items].map((i) => [i.name.toLowerCase(), i])).values()];
    if (merged.length > 10) {
      setError(t('Choose up to 10 ingredients.', '最多选择 10 种食材。'));
      return;
    }
    setSelected(merged);
    query('');
  }
  function task(label: string, work: (signal: AbortSignal) => Promise<void>) {
    stop();
    const c = new AbortController();
    controller.current = c;
    setBusy(label);
    setError('');
    retry.current = () => task(label, work);
    work(c.signal)
      .catch(() => {
        if (!c.signal.aborted)
          setError(
            t(
              'Couldn’t finish that request. Try again or use the offline cookbook.',
              '请求未完成，请重试或使用离线食谱。',
            ),
          );
      })
      .finally(() => {
        if (controller.current === c) setBusy('');
      });
  }
  function parse(input: string, voice = false) {
    if (!input.trim()) return;
    if (!online || local) {
      add(
        input
          .trim()
          .split(/[,，、]+/)
          .map((name) => name.trim())
          .filter(Boolean)
          .map(itemFor),
      );
      return;
    }
    task(t('Reading ingredients…', '正在识别食材…'), async (signal) => {
      const data = await parseIngredientText(input, locale, voice, signal);
      if (!data.ingredients.length) throw new Error();
      if (!signal.aborted) add(data.ingredients);
    });
  }
  useEffect(() => {
    if (!visible || !image) return;
    clearPhoto();
    if (!online) {
      setError(t('Reconnect to scan a photo.', '请联网后再识别照片。'));
      return;
    }
    task(t('Scanning photo…', '正在识别照片…'), async (signal) => {
      const data = await uploadIngredientImage(await downsize(image), locale, signal);
      if (!data.ingredients.length) throw new Error();
      if (!signal.aborted) add(data.ingredients);
    });
  }, [image, visible]);
  function listen() {
    if (speech) {
      speech.stop();
      return;
    }
    if (!Voice) return;
    const voice = new Voice();
    voice.lang = locale === 'zh' ? 'zh-CN' : 'en-US';
    voice.onresult = (e) => {
      query(e.results[0][0].transcript);
      parse(e.results[0][0].transcript, true);
    };
    voice.onerror = () =>
      setError(t('Check microphone access or type your ingredients.', '请检查麦克风权限或输入食材。'));
    voice.onend = () => setSpeech(undefined);
    setSpeech(voice);
    voice.start();
  }
  function findLocal() {
    stop();
    setLocal(true);
    setError('');
    setResults(
      filtered.filter((d) =>
        selected.some((item) =>
          d.ingredients.some((i) => {
            const key = foodID(item.name);
            return (
              (key && key === foodID(i.name)) ||
              [i.name, t(i.name)].some((name) => name.toLowerCase().includes(item.name.toLowerCase()))
            );
          }),
        ),
      ),
    );
  }
  function find() {
    setLast(selected);
    if (!online || local) {
      findLocal();
      return;
    }
    setResults(null);
    task(t('Finding recipes…', '正在推荐食谱…'), async (signal) => {
      let count = 0;
      await streamRecommendations(
        profile(avoid),
        selected,
        quick ? 'Only meals ready within 15 minutes.' : 'Recommend recipes for two.',
        { locale, pinyinMode: false, signal },
        (event) => {
          if (event.type === 'error') throw new Error();
          if (signal.aborted || event.type !== 'card' || event.cardType !== 'recipe-card') return;
          const list = (event.props.data as RecommendationResponse).recipes
            .map((r) => ({
              id: r.id,
              name: r.name,
              minutes: r.estimatedTimeMinutes,
              remote: r,
              verified: r.verifiedExclusions,
              avoid: [],
              ingredients: r.ingredients ?? [],
              steps: [],
              warnings: r.riskAlerts,
            }))
            .filter((d) => allowed(d, avoid) && (!quick || d.minutes <= 15));
          count = list.length;
          setResults(list);
        },
      );
      if (!count) throw new Error();
    });
  }
  function detail(d: Dish, save: boolean) {
    if (!d.remote || d.steps.length) {
      (save ? actions.toggle : actions.open)(d);
      return;
    }
    task(t('Preparing directions…', '正在生成步骤…'), async (signal) => {
      let full: Dish | undefined;
      await streamGeneratedRecipeDetail(
        {
          recipe: d.remote!,
          profileId: 'kitchen',
          profile: profile(avoid),
          ingredients: d.ingredients.map((i, n) => ({ ...itemFor(i.name, n), quantity: i.quantity })),
          locale,
          signal,
          pinyinMode: false,
        },
        (event) => {
          if (event.type === 'error') throw new Error();
          if (event.type === 'card' && event.cardType === 'recipe-detail') {
            const data = event.props.data as RecipeDetail;
            if (data.steps?.length)
              full = { ...d, steps: data.steps, ingredients: data.ingredients, warnings: data.riskAlerts };
          }
        },
      );
      if (signal.aborted) return;
      if (!full || !allowed(full, avoid)) throw new Error();
      const ready = full;
      setResults((list) => list?.map((item) => (item.id === ready.id ? ready : item)) ?? null);
      if (save) actions.toggle(ready);
      else actions.open(ready);
    });
  }
  useEffect(() => {
    if (!visible) {
      stop();
      setFact('');
      if (speech) {
        speech.onresult = () => {};
        speech.stop();
      }
    }
  }, [visible, speech]);
  if (!visible) return null;
  const choose = (id: string) => selected.some((i) => foodID(i.name) === id);
  const list = results?.filter((d) => allowed(d, avoid)) ?? matches;
  return (
    <section className="page">
      <h1>{t('Search', '搜索')}</h1>
      <form
        className="lookup row"
        onSubmit={(e) => {
          e.preventDefault();
          parse(q);
        }}
      >
        <Search />
        <input
          value={q}
          type="search"
          maxLength={300}
          onChange={(e) => {
            query(e.target.value);
            reset();
          }}
          aria-label={t('Search recipes or ingredients', '搜索食谱或食材')}
          placeholder={t('Search recipes or ingredients', '搜索食谱或食材')}
        />
        {Voice && (
          <button
            type="button"
            className="circle"
            aria-pressed={!!speech}
            onClick={listen}
            aria-label={t('Dictate ingredients', '口述食材')}
          >
            <Mic />
          </button>
        )}
        <button type="button" className="circle" onClick={scan} aria-label={t('Choose a photo', '选择照片')}>
          <Camera />
        </button>
        {text && (
          <button className="primary" disabled={!!busy}>
            <Plus />
            {t('Add', '添加')}
          </button>
        )}
      </form>
      <div className="chips">
        <button
          aria-pressed={quick}
          onClick={() => {
            reset();
            setQuick(!quick);
          }}
        >
          {t('Quick meals', '快手菜')} · 15 {t('min', '分钟')}
        </button>
        {!!last.length && !selected.length && (
          <button onClick={() => add(last)}>{t('Use last ingredients', '使用上次的食材')}</button>
        )}
        {online && local && (
          <button
            onClick={() => {
              reset();
              setLocal(false);
            }}
          >
            {t('Go online', '返回在线模式')}
          </button>
        )}
      </div>
      <div className="between">
        <h2>{t('Ingredients', '食材')}</h2>
        {!text && (
          <button className="link" onClick={() => setExpanded(!expanded)}>
            {expanded ? t('Show less', '收起') : t('See all', '全部食材')}
          </button>
        )}
      </div>
      <div className="pantry">
        {ingredients.slice(0, expanded || text ? 32 : 8).map((p) => (
          <button
            key={p.id}
            disabled={!!busy}
            aria-pressed={choose(p.id)}
            onClick={() => {
              if (choose(p.id)) {
                reset();
                setSelected(selected.filter((i) => foodID(i.name) !== p.id));
              } else add([itemFor(t(p.name), selected.length)]);
            }}
          >
            <img alt="" src={photo(p.id)} />
            {choose(p.id) && <Check />}
            {t(p.name)}
          </button>
        ))}
      </div>
      {!!selected.length && (
        <section className="selection">
          <div className="between">
            <h3>{t('Your ingredients', '已选食材')}</h3>
            <button
              onClick={() => {
                reset();
                setSelected([]);
              }}
            >
              {t('Start over', '重新开始')}
            </button>
          </div>
          <div className="chips">
            {selected.map((i, n) => (
              <span key={i.name}>
                <button
                  disabled={!online || !!busy || local}
                  onClick={() =>
                    task(t('Looking up…', '查询中…'), async (signal) => {
                      const info = await fetchIngredientKnowledge(i.name, { locale, pinyinMode: false });
                      if (!signal.aborted) setFact(info.kidFact);
                    })
                  }
                >
                  {t(i.name)} {i.quantity}
                  {online && !local && <Info size={16} />}
                </button>
                <button
                  aria-label={t('Remove', '移除') + ' ' + i.name}
                  onClick={() => {
                    reset();
                    setSelected(selected.filter((_, idx) => n !== idx));
                  }}
                >
                  <X size={17} />
                </button>
              </span>
            ))}
          </div>
          {!busy && (
            <button className="primary" onClick={find}>
              {t('Find recipes', '查找菜谱')}
            </button>
          )}
        </section>
      )}
      {busy && (
        <div className="notice" role="status">
          {busy}
          <button className="link" onClick={stop}>
            {t('Stop', '停止')}
          </button>
        </div>
      )}
      {error && (
        <div className="notice" role="alert">
          {error}
          {retry.current && (
            <button className="link" onClick={() => retry.current?.()}>
              {t('Try again', '重试')}
            </button>
          )}
          <button
            className="link"
            onClick={() => {
              if (selected.length) findLocal();
              else {
                reset();
                setLocal(true);
              }
            }}
          >
            {t('Browse offline', '浏览离线食谱')}
          </button>
        </div>
      )}
      <h2>
        {results
          ? local
            ? t('With your ingredients', '用现有食材做')
            : t('Murphy’s ideas', '墨菲的推荐')
          : t('Recipes', '食谱')}
      </h2>
      {list.length ? (
        <Cards
          list={list}
          actions={{ ...actions, open: (d) => detail(d, false), toggle: (d) => detail(d, true) }}
        />
      ) : (
        <p>{t('No matching recipes. Try another ingredient.', '没有匹配的食谱，试试其他食材。')}</p>
      )}
      {fact && (
        <Modal label={t('Fun fact', '小知识')} close={() => setFact('')}>
          <div className="inside">
            <h2>{t('Fun fact', '小知识')}</h2>
            <p>{fact}</p>
          </div>
        </Modal>
      )}
    </section>
  );
}
