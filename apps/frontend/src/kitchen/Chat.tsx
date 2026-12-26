import { useEffect, useRef, useState } from 'react';
import {
  ArrowUpRight,
  BowlFood,
  CookingPot,
  Sparkle,
  List,
  NotePencil,
  PushPin,
  PencilSimple,
  SpeakerHigh,
  Copy,
  ArrowsClockwise,
  ThumbsUp,
  ThumbsDown,
  Trash,
  X,
  ArrowRight,
  Check,
  Plus,
} from '@phosphor-icons/react';
import { chatStream } from '../lib/api';
import { speak, stopSpeaking } from '../lib/speech';
import type { IngredientItem, RecipeRecommendation } from '../types';
import { allowed, dishes, dishPhoto, translate, useStored, type Locale, type Dish } from './data';
import { type Actions, Save, Facts } from './UI';
import { ChatComposer } from './ChatComposer';
import { scaledQuantity, type useShopping } from './Shopping';
import { deleteMedia, readMedia, useMediaUrl, writeMedia } from './chatMedia';
import { advance, ReplyActivity, startActivity, type Activity } from './ReplyActivity';
import './chat.css';

type Proposal = {
  action: 'remember' | 'shopping' | 'save' | 'cook';
  index?: number;
  value?: string;
  recipe?: Dish;
};
type Line = {
  id: string;
  role: 'user' | 'assistant';
  text: string;
  cards?: Dish[];
  foods?: IngredientItem[];
  media?: string;
  proposal?: Proposal;
  failed?: boolean;
  rating?: boolean;
  pending?: boolean;
  activity?: Activity;
};
type Thread = { id: string; title: string; pinned?: boolean; context?: Dish; draft: string; lines: Line[] };
type Props = {
  active: boolean;
  locale: Locale;
  online: boolean;
  available: Dish[];
  avoid: string[];
  actions: Actions;
  ask?: Dish;
  clearAsk: () => void;
  shopping: ReturnType<typeof useShopping>;
  cook: (d: Dish) => void;
};
const brand = import.meta.env.BASE_URL + 'brand/';
const id = () => crypto.randomUUID();
function fresh(context?: Dish): Thread {
  return { id: id(), title: context?.name ?? '', context, draft: '', lines: [] };
}
function fromCard(r: RecipeRecommendation, avoid: string[]): Dish {
  if (r.id.startsWith('murphy.')) {
    const local = dishes.find((d) => 'murphy.' + d.id === r.id);
    if (!local || !allowed(local, avoid)) throw new Error('Invalid catalog selection');
    return local;
  }
  return {
    id: r.id,
    name: r.name,
    minutes: r.estimatedTimeMinutes,
    servings: r.servings,
    remote: r,
    verified: r.verifiedExclusions,
    avoid: [],
    ingredients: r.ingredients ?? [],
    steps: [],
    warnings: r.riskAlerts,
  };
}
function localMeals(text: string, available: Dish[], locale: Locale) {
  const query = text.toLowerCase(),
    zh = translate('zh'),
    t = translate(locale);
  const words = query
    .split(/[^\p{L}]+/u)
    .filter(
      (w) =>
        w.length > 2 &&
        ![
          'what',
          'with',
          'the',
          'can',
          'and',
          'make',
          'have',
          'for',
          'ideas',
          'dinner',
          'minute',
          'minutes',
          'today',
          'surprise',
          'quick',
        ].includes(w),
    );
  const limit = query.includes('15') ? 15 : query.includes('20') || query.includes('quick') ? 20 : Infinity;
  const pool = available.filter((d) => d.minutes <= limit);
  const scores = pool.map((d) => {
    const names = [d.name, ...d.ingredients.map((i) => i.name)].flatMap((n) => [
      n.toLowerCase(),
      zh(n),
      t(n),
    ]);
    const score = names.some((n) => n && query.includes(n))
      ? 10
      : words.filter((w) => names.some((n) => n.includes(w))).length;
    return { d, score };
  });
  if (!scores.some((s) => s.score))
    return !words.length || /推荐|惊喜|分钟/.test(query) ? pool.slice(0, 3) : [];
  return scores
    .filter((s) => s.score)
    .sort((a, b) => b.score - a.score)
    .slice(0, 3)
    .map((s) => s.d);
}
function Attachment({ file }: { file: Blob }) {
  const src = useMediaUrl(file);
  if (!src) return null;
  return file.type.startsWith('audio/') ? <audio controls src={src} /> : <img src={src} alt="" />;
}
function Attachments({ media }: { media: string }) {
  const [files, setFiles] = useState<Blob[]>([]);
  useEffect(() => {
    let live = true;
    readMedia(media)
      .then((stored) => {
        if (live && stored) setFiles(stored);
      })
      .catch(() => {});
    return () => {
      live = false;
    };
  }, [media]);
  return (
    <div className="talk-media">
      {files.map((file, index) => (
        <Attachment key={media + ':' + index} file={file} />
      ))}
    </div>
  );
}

export function Chat({
  active,
  locale,
  online,
  available,
  avoid,
  actions,
  ask,
  clearAsk,
  shopping,
  cook,
}: Props) {
  const { t } = actions;
  const [threads, store] = useStored<Thread[]>('murphy.web.chats.v3', [fresh()]);
  const [memory, remember] = useStored<string[]>('murphy.web.memory.v3', []);
  const [drawer, show] = useState(false);
  const [busy, setBusy] = useState(false);
  const [replyID, setReplyID] = useState('');
  const [notice, notify] = useState('');
  const controller = useRef<AbortController | null>(null);
  const scroll = useRef<HTMLDivElement>(null);
  const current = threads[0];
  const { lines, context, draft } = current;
  const modify = (fn: (c: Thread) => Thread) =>
    store((all) => all.map((c) => (c.id === current.id ? fn(c) : c)));
  const update = (key: string, patch: Partial<Line>) =>
    modify((c) => ({ ...c, lines: c.lines.map((l) => (l.id === key ? { ...l, ...patch } : l)) }));
  const setDraft = (draft: string) => modify((c) => ({ ...c, draft }));
  function stop() {
    controller.current?.abort();
    controller.current = null;
    setBusy(false);
    modify((c) => ({
      ...c,
      lines: c.lines.map((l) =>
        l.pending ? { ...l, failed: true, pending: false, activity: undefined } : l,
      ),
    }));
  }
  function switchTo(thread: Thread) {
    stop();
    stopSpeaking();
    show(false);
    notify('');
    store((all) => [
      thread,
      ...all.filter((c) => c.id !== thread.id && (c.context || c.lines.length || c.draft)),
    ]);
  }
  useEffect(() => () => controller.current?.abort(), []);
  useEffect(() => {
    if (ask) {
      switchTo(fresh(ask));
      clearAsk();
    }
  }, [ask]);
  useEffect(() => {
    if (!active) {
      show(false);
      stopSpeaking();
    }
  }, [active]);
  useEffect(() => {
    if (!notice) return;
    const timer = setTimeout(() => notify(''), 2800);
    return () => clearTimeout(timer);
  }, [notice]);
  useEffect(() => {
    if (scroll.current && active) scroll.current.scrollTop = scroll.current.scrollHeight;
  }, [lines, current.id, active]);
  function dispose(removed: Line[], remaining: Thread[]) {
    const kept = new Set(remaining.flatMap((c) => c.lines.map((l) => l.media)));
    for (const l of removed)
      if (l.media && !kept.has(l.media))
        void deleteMedia(l.media).catch(() => window.dispatchEvent(new Event('storage-full')));
  }
  function removeThread(c: Thread) {
    if (!confirm(t('Delete this chat and its attachments?', '删除对话和附件？'))) return;
    if (c.id === current.id) stop();
    const rest = threads.filter((s) => s.id !== c.id);
    store(rest.length ? rest : [fresh()]);
    dispose(c.lines, rest);
  }
  function removeLine(line: Line) {
    if (!confirm(t('Delete this message?', '删除消息？'))) return;
    const rest = threads.map((c) =>
      c.id === current.id ? { ...c, lines: c.lines.filter((l) => l.id !== line.id) } : c,
    );
    store(rest);
    dispose([line], rest);
  }
  async function send(text: string, photos: Blob[], audio: Blob | undefined, foods: IngredientItem[]) {
    if (!text.trim() || busy) return;
    const line: Line = { id: id(), role: 'user', text, foods };
    const files = audio ? [...photos, audio] : photos;
    if (files.length) {
      try {
        await writeMedia(line.id, files);
        line.media = line.id;
      } catch {
        window.dispatchEvent(new Event('storage-full'));
      }
    }
    await reply(current, line, !online);
  }
  function retry(index: number, offline = false) {
    const part = lines.slice(0, index + 1);
    const n = part.map((l) => l.role).lastIndexOf('user');
    if (n < 0) return;
    const thread = { ...current, lines: part.slice(0, n) };
    if (index < lines.length - 1 || (offline && lines[index]?.pending && lines[index]?.text)) {
      thread.id = id();
      switchTo(thread);
    }
    void reply(thread, lines[n], offline || !online);
  }
  async function reply(thread: Thread, user: Line, offline: boolean) {
    if (controller.current) return;
    const answer: Line = { id: id(), role: 'assistant', text: '', pending: !offline };
    const recipes =
      thread.lines
        .slice()
        .reverse()
        .find((l) => l.cards?.length)?.cards ?? (thread.context ? [thread.context] : []);
    if (offline) {
      const candidates = [...available, ...actions.saved.filter((d) => d.remote && allowed(d, avoid))];
      const search = [user.text, ...(user.foods ?? []).map((f) => f.name)].join(' ');
      answer.cards = localMeals(search, candidates, locale);
      answer.text = answer.cards.length
        ? t('Here’s what we can make offline.', '离线时也能做这些菜。')
        : t('No local match. Try another ingredient.', '没有匹配的本地菜谱，换一种食材试试。');
    }
    const patch = (changes: Partial<Line>) =>
      store((all) =>
        all.map((c) =>
          c.id === thread.id
            ? { ...c, lines: c.lines.map((l) => (l.id === answer.id ? { ...l, ...changes } : l)) }
            : c,
        ),
      );
    store((all) =>
      all.map((c) =>
        c.id === thread.id
          ? {
              ...thread,
              title: thread.title || user.text.slice(0, 38),
              draft: '',
              lines: [...thread.lines, user, answer],
            }
          : c,
      ),
    );
    if (offline) return;
    const request = new AbortController();
    controller.current = request;
    setBusy(true);
    setReplyID(answer.id);
    let activity = startActivity(t('Connecting…', '正在连接…'));
    patch({ activity });
    let content = '',
      cards: Dish[] = [],
      finished = false;
    try {
      await chatStream(
        {
          message: user.text,
          catalogVersion: 'phone-v1',
          supportsServingCards: true,
          locale,
          allergens: avoid,
          memory,
          recipes: recipes.map(({ name, ingredients, servings, selectedServings }) => ({
            name,
            servings: selectedServings ?? servings ?? 2,
            ingredients: selectedServings
              ? ingredients.map(({ name, quantity }) => ({
                  name,
                  quantity: scaledQuantity(quantity, selectedServings / (servings || 2), translate('en')),
                }))
              : ingredients,
          })),
          ingredients: user.foods ?? [],
          favorites: actions.saved.slice(0, 30).map((d) => t(d.name)),
          history: thread.lines.slice(-16).map((l) => ({
            role: l.role,
            text: [l.text, ...(l.cards ?? []).map((d) => d.name), ...(l.foods ?? []).map((i) => i.name)]
              .join(' ')
              .slice(0, 2000),
          })),
        },
        request.signal,
        (event) => {
          if (request.signal.aborted) return;
          if (event.type === 'error') throw new Error();
          if (event.type === 'finish') finished = true;
          if (event.type === 'status') {
            activity = advance(activity, event);
            patch({ activity });
          }
          if (event.type === 'text-delta') {
            content += event.delta;
            patch({ text: content });
          }
          if (event.type === 'card' && event.cardType === 'recipe-card') {
            cards = (event.props.data as { recipes: RecipeRecommendation[] }).recipes.map((r) =>
              fromCard(r, avoid),
            );
            patch({ cards });
          }
          if (event.type === 'card' && event.cardType === 'serving-change') {
            const { servings } = event.props.data as { servings: number };
            if (
              recipes.length !== 1 ||
              !allowed(recipes[0], avoid) ||
              !Number.isInteger(servings) ||
              servings < 1 ||
              servings > 12
            )
              throw new Error('Invalid serving change');
            cards = [{ ...recipes[0], selectedServings: servings }];
            patch({ cards });
          }
          if (event.type === 'card' && event.cardType === 'kitchen-action') {
            const p = event.props.data as Proposal;
            patch({ proposal: { ...p, recipe: (cards.length ? cards : recipes)[(p.index ?? 0) - 1] } });
          }
        },
      );
      if (!finished || !content) throw new Error();
      patch({
        pending: false,
        activity: { ...activity, duration: Math.max(0, Date.now() - activity.started) },
      });
    } catch {
      if (!request.signal.aborted) patch({ pending: false, failed: true, activity: undefined });
    } finally {
      if (controller.current === request) {
        controller.current = null;
        setBusy(false);
      }
    }
  }
  function confirmAction(line: Line, p: Proposal) {
    const d = p.recipe;
    if (p.action === 'remember' && p.value)
      remember([p.value, ...memory.filter((n) => n !== p.value)].slice(0, 20));
    if (d && allowed(d, avoid)) {
      if (p.action === 'save' && !actions.saved.some((s) => s.id === d.id)) actions.toggle(d);
      if (p.action === 'shopping') {
        shopping.addDish(d, d.selectedServings);
        notify(t('Added to shopping', '已加入购物清单'));
      }
      if (p.action === 'cook') cook(d);
    }
    update(line.id, { proposal: undefined });
  }
  const prompts = context
    ? [
        t('Make it for four', '改成四人份'),
        t('What can I substitute?', '有什么食材可以替换？'),
        t('Add to my shopping list', '加入购物清单'),
      ]
    : [
        t('Use what I have', '用现有食材做菜'),
        t('A 15-minute dinner', '推荐 15 分钟晚餐'),
        t('Surprise me', '给我一个惊喜'),
      ];
  const tools = {
    remember: t('Remember', '记住'),
    shopping: t('Add to shopping', '加入购物清单'),
    save: t('Save', '收藏'),
    cook: t('Start cooking', '开始做菜'),
  };
  const editMemory = (index: number) => {
    const value = prompt(t('Food preference', '饮食偏好'), memory[index] ?? '')
      ?.trim()
      .slice(0, 160);
    if (value) {
      const updated = memory.slice();
      updated[index] = value;
      remember(updated);
    }
  };
  return (
    <section hidden={!active} className="chat3">
      <div className="chat-head">
        <button aria-label={t('Chats', '聊天记录')} onClick={() => show(!drawer)}>
          <List />
        </button>
        <h1>Chat</h1>
        <button aria-label={t('New chat', '新对话')} onClick={() => switchTo(fresh())}>
          <NotePencil />
        </button>
      </div>
      {drawer && (
        <>
          <button
            className="drawer-back"
            aria-label={t('Close history', '关闭历史')}
            onClick={() => show(false)}
          />
          <aside className="chat-drawer">
            <header>
              <h2>{t('Chats', '聊天记录')}</h2>
              <button aria-label={t('Close', '关闭')} onClick={() => show(false)}>
                <X />
              </button>
            </header>
            {[...threads]
              .sort((a, b) => Number(!!b.pinned) - Number(!!a.pinned))
              .map((c) => (
                <div className="drawer-row" key={c.id}>
                  <button onClick={() => switchTo(c)}>{c.title || t('New chat', '新对话')}</button>
                  <button
                    aria-label={c.pinned ? t('Unpin', '取消置顶') : t('Pin', '置顶')}
                    onClick={() =>
                      store((all) => all.map((s) => (s.id === c.id ? { ...s, pinned: !s.pinned } : s)))
                    }
                  >
                    <PushPin weight={c.pinned ? 'fill' : 'regular'} />
                  </button>
                  <button
                    aria-label={t('Rename', '重命名')}
                    onClick={() => {
                      const title = prompt(t('Rename', '重命名'), c.title)?.trim().slice(0, 80);
                      if (title) store((all) => all.map((s) => (s.id === c.id ? { ...s, title } : s)));
                    }}
                  >
                    <PencilSimple />
                  </button>
                  <button aria-label={t('Delete chat', '删除对话')} onClick={() => removeThread(c)}>
                    <Trash />
                  </button>
                </div>
              ))}
            <header>
              <h3>{t('Memory', '记忆')}</h3>
              <button
                disabled={memory.length >= 20}
                aria-label={t('Add a preference', '添加偏好')}
                onClick={() => editMemory(memory.length)}
              >
                <Plus />
              </button>
            </header>
            <p>
              {t(
                'Sent with online chats. Set food exclusions separately in My kitchen.',
                '联网时会发送这些偏好。过敏原请在厨房设置中选择。',
              )}
            </p>
            {memory.map((m, i) => (
              <div className="drawer-row" key={i}>
                <button onClick={() => editMemory(i)}>{m}</button>
                <button
                  aria-label={t('Remove', '移除')}
                  onClick={() => remember(memory.filter((_, n) => n !== i))}
                >
                  <Trash />
                </button>
              </div>
            ))}
            {!!memory.length && (
              <button
                onClick={() => {
                  if (confirm(t('Clear memory?', '清空记忆？'))) remember([]);
                }}
              >
                {t('Clear memory', '清空记忆')}
              </button>
            )}
          </aside>
        </>
      )}
      {context && (
        <div className="chat-context">
          {t(context.name)}
          <button
            aria-label={t('Remove', '移除')}
            onClick={() => modify((c) => ({ ...c, context: undefined }))}
          >
            <X />
          </button>
        </div>
      )}
      {!lines.length ? (
        <div className="chat-welcome">
          <img src={brand + 'mascot.png'} alt="Murphy" />
          <h2>
            {context
              ? t('What would you like to know?', '想问这道菜的什么？')
              : t('What’s cooking\ntoday?', '今天想做点什么？')}
          </h2>
          {prompts.map((p, i) => {
            const Icon = [BowlFood, CookingPot, Sparkle][i];
            return (
              <button
                key={p}
                onClick={() => {
                  if (!context && !i) {
                    setDraft(t('I have ', '我有'));
                    document.querySelector<HTMLTextAreaElement>('.chat3 textarea')?.focus();
                  } else void send(p, [], undefined, []);
                }}
              >
                <Icon weight="duotone" />
                {p}
                <ArrowUpRight />
              </button>
            );
          })}
        </div>
      ) : (
        <div className="messages3" ref={scroll} role="log">
          {lines.map((line, i) => {
            const mine = line.role === 'user',
              streaming = busy && line.pending && replyID === line.id,
              p = line.proposal;
            return (
              <article key={line.id} className={mine ? 'mine' : 'reply'}>
                <div className="bubble">
                  {!mine && (
                    <img
                      className={streaming ? 'reply-pulse' : undefined}
                      src={brand + 'badge.png'}
                      alt="Murphy"
                    />
                  )}
                  <div>
                    {line.media && <Attachments media={line.media} />}
                    {line.activity && (streaming || line.activity.duration != null) && (
                      <ReplyActivity
                        activity={line.activity}
                        t={t}
                        offline={() => {
                          stop();
                          retry(i, true);
                        }}
                      />
                    )}
                    <span>{line.text}</span>
                  </div>
                </div>
                {!!line.cards?.length && (
                  <div className="chat-cards">
                    {line.cards
                      .filter((d) => allowed(d, avoid))
                      .map((d) => (
                        <article key={d.id}>
                          <button className="card" onClick={() => actions.open(d)}>
                            <img src={dishPhoto(d)} alt="" />
                            <strong>{t(d.name)}</strong>
                            {d.remote?.fitReasons?.[0] && <small>{d.remote.fitReasons[0]}</small>}
                            <Facts dish={d} t={t} />
                            <ArrowRight className="view-dish" />
                          </button>
                          <Save dish={d} actions={actions} />
                        </article>
                      ))}
                  </div>
                )}
                {p && (p.value || (p.recipe && allowed(p.recipe, avoid))) && (
                  <div className="confirm-tool">
                    <button onClick={() => confirmAction(line, p)}>
                      <Check />
                      {tools[p.action]} · {p.value ?? t(p.recipe!.name)}
                    </button>
                    <button
                      aria-label={t('Cancel', '取消')}
                      onClick={() => update(line.id, { proposal: undefined })}
                    >
                      <X />
                    </button>
                  </div>
                )}
                {!busy && (line.failed || line.pending) && (
                  <div className="chat-error">
                    <p role="alert">{t('Reply interrupted.', '回复中断。')}</p>
                    <button onClick={() => retry(i)}>{t('Try again', '重试')}</button>
                    <button onClick={() => retry(i, true)}>{t('Browse offline', '离线查找')}</button>
                  </div>
                )}
                {!busy && (
                  <div className="talk-actions">
                    <button
                      aria-label={t('Copy', '复制')}
                      onClick={() =>
                        navigator.clipboard
                          .writeText(line.text)
                          .then(() => notify(t('Copied', '已复制')))
                          .catch(() => notify(t('Select text to copy', '请选择文字复制')))
                      }
                    >
                      <Copy />
                    </button>
                    {mine ? (
                      <button
                        aria-label={t('Edit in new chat', '编辑为新对话')}
                        onClick={() =>
                          switchTo({ ...current, id: id(), draft: line.text, lines: lines.slice(0, i) })
                        }
                      >
                        <PencilSimple />
                      </button>
                    ) : (
                      <>
                        <button
                          aria-label={t('Read aloud', '朗读')}
                          onClick={() => speak(line.text, locale === 'en' ? 'en-US' : 'zh-CN')}
                        >
                          <SpeakerHigh />
                        </button>
                        <button aria-label={t('Regenerate', '重新生成')} onClick={() => retry(i)}>
                          <ArrowsClockwise />
                        </button>
                        {[true, false].map((like) => {
                          const Icon = like ? ThumbsUp : ThumbsDown;
                          return (
                            <button
                              key={String(like)}
                              aria-label={like ? t('Helpful', '喜欢') : t('Unhelpful', '不喜欢')}
                              onClick={() =>
                                update(line.id, { rating: line.rating === like ? undefined : like })
                              }
                            >
                              <Icon weight={line.rating === like ? 'fill' : 'regular'} />
                            </button>
                          );
                        })}
                      </>
                    )}
                    <button aria-label={t('Delete message', '删除消息')} onClick={() => removeLine(line)}>
                      <Trash />
                    </button>
                  </div>
                )}
              </article>
            );
          })}
        </div>
      )}
      {notice && (
        <div role="status" className="chat-note">
          {notice}
        </div>
      )}
      <ChatComposer key={current.id} {...{ draft, setDraft, busy, stop, send, locale, online, active }} />
    </section>
  );
}
