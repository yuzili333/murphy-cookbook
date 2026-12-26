import { startActivity, advance, ReplyActivity, type Activity } from './ReplyActivity';
import { useEffect, useLayoutEffect, useRef, useState, type Dispatch, type SetStateAction } from 'react';
import {
  ArrowLeft,
  ArrowRight,
  ChatCircleDots,
  Check,
  Clock,
  HandPalm,
  List,
  Minus,
  PaperPlaneTilt,
  Plus,
  Star,
  SpeakerHigh,
} from '@phosphor-icons/react';
import { scaledQuantity, type useShopping } from './Shopping';
import { askStep, cookingFeedback, matchRecipeVideo } from '../lib/api';
import { speak, stopSpeaking } from '../lib/speech';
import {
  dishPhoto,
  stepInstructions,
  type Step,
  photo,
  type Dish,
  type Locale,
  type Progress,
  type Translate,
} from './data';
import { Facts, Modal, Save, type Actions } from './UI';
import { slideStyle, useSwipe } from './useSwipe';

type Props = {
  actions: Actions;
  shopping: ReturnType<typeof useShopping>;
  ask: (dish: Dish) => void;
  autoStart?: boolean;
  dish: Dish;
  locale: Locale;
  avoid: string[];
  online: boolean;
  progress: Progress | null;
  setProgress: Dispatch<SetStateAction<Progress | null>>;
  read: boolean;
  close: () => void;
  finish: () => void;
  rate: (liked: boolean) => void;
};
function Instructions({ step, t }: { step: Step; t: Translate }) {
  const { instruction, adult } = stepInstructions(step, t);
  return (
    <>
      {instruction && <p>{instruction}</p>}
      {adult && (
        <p className="adult">
          <HandPalm size={22} weight="duotone" aria-hidden="true" />
          <span>{adult}</span>
        </p>
      )}
    </>
  );
}
function Timer({
  deadline,
  seconds,
  t,
  set,
}: {
  deadline?: number;
  seconds: number;
  t: Translate;
  set: (deadline?: number) => void;
}) {
  const [now, time] = useState(Date.now);
  useEffect(() => {
    if (!deadline) return;
    const id = setInterval(() => time(Date.now()), 500);
    return () => clearInterval(id);
  }, [deadline]);
  const left = deadline ? Math.max(0, Math.ceil((deadline - now) / 1000)) : 0;
  return (
    <button
      className="row timer"
      onClick={() => {
        time(Date.now());
        set(left ? undefined : Date.now() + seconds * 1000);
      }}
    >
      <Clock size={22} weight="duotone" />
      {left
        ? Math.floor(left / 60) + ':' + String(left % 60).padStart(2, '0') + ' · ' + t('Cancel', '取消')
        : deadline
          ? t('Time’s up · Restart', '时间到 · 重新开始')
          : t('Start timer', '开始计时') + ' · ' + seconds / 60 + ' ' + t('min', '分钟')}
    </button>
  );
}
function Question({ dish, progress, locale, avoid, online, actions: { t } }: Props) {
  const [draft, setDraft] = useState('');
  const [history, update] = useState<{ role: string; text: string }[]>([]);
  const [busy, setBusy] = useState(false);
  const [activity, setActivity] = useState<Activity>();
  const [answer, setAnswer] = useState('');
  const [failed, setFailed] = useState(false);
  const active = useRef<AbortController | null>(null);
  useEffect(() => () => active.current?.abort(), []);
  const step = dish.steps[progress!.index];
  async function send() {
    if (!draft.trim() || busy) return;
    const c = new AbortController();
    active.current = c;
    setBusy(true);
    setActivity(startActivity(t('Reviewing this step…', '正在查看当前步骤…')));
    setAnswer('');
    setFailed(false);
    let result = '';
    let previous = '';
    try {
      await askStep(
        {
          recipe: dish.name,
          step: [step.title, step.description, step.parentAction].join(' ').slice(0, 600),
          history: history.slice(-8),
          question: draft.trim(),
          ingredients: dish.ingredients.map((i) => i.name),
          allergens: avoid,
          locale,
        },
        c.signal,
        (delta) => {
          if (previous === delta) return;
          previous = delta;
          result += delta;
          setAnswer(result);
        },
        (event) => setActivity((current) => current && advance(current, event)),
      );
      if (!result.trim()) throw new Error();
      update([
        ...history,
        { role: 'user', text: draft },
        { role: 'assistant', text: result.trim().slice(0, 600) },
      ]);
      setDraft('');
    } catch {
      if (!c.signal.aborted) setFailed(true);
    } finally {
      setAnswer('');
      setBusy(false);
    }
  }
  return online ? (
    <details className="questions">
      <summary>{t('Ask Murphy', '问问墨菲')}</summary>
      {history.map((m, i) => (
        <p key={i} className={m.role}>
          {m.text}
        </p>
      ))}
      {busy && activity && <ReplyActivity t={t} activity={activity} />}
      {busy && answer && <p>{answer}</p>}
      {failed && <p role="alert">{t('Please try again.', '请重试。')}</p>}
      <form
        className="lookup row"
        onSubmit={(e) => {
          e.preventDefault();
          void send();
        }}
      >
        <input
          disabled={busy}
          value={draft}
          maxLength={500}
          placeholder={t('Question about this step', '这一步怎么做？')}
          onChange={(e) => setDraft(e.target.value)}
        />
        {busy ? (
          <button type="button" onClick={() => active.current?.abort()}>
            {t('Stop', '停止')}
          </button>
        ) : (
          <button className="circle" aria-label={t('Send', '发送')} disabled={!draft.trim()}>
            <PaperPlaneTilt size={22} weight="duotone" />
          </button>
        )}
      </form>
    </details>
  ) : (
    <details>
      <summary>{t('Offline tips', '离线提示')}</summary>
      <p>{t(step.tip || step.parentAction || step.description)}</p>
    </details>
  );
}

export function Recipe(props: Props) {
  const { actions, locale, dish, progress, setProgress, read, close, finish, rate, online } = props;
  const { t } = actions;
  const [phase, setPhase] = useState<'detail' | 'guide' | 'done'>('detail');
  const base = dish.servings || 2;
  const [servings, setServings] = useState(dish.selectedServings ?? base);
  const [added, setAdded] = useState(false);
  const started = useRef(false);
  function adjust(change: number) {
    setServings((n) => n + change);
    setAdded(false);
  }
  const [checked, tick] = useState<number[]>([]);

  const [feedback, reply] = useState('');
  const [rating, setRating] = useState<boolean>();
  const [video, setVideo] = useState('');
  const [videoError, setVideoError] = useState(false);
  const same = progress?.dish.id === dish.id;
  const index = same && dish.steps[progress.index] ? progress.index : 0;
  const step = dish.steps[index];
  const { instruction, adult } = stepInstructions(step, t);
  const spoken = [t(step.title), adult, instruction, step.tip && t(step.tip)].filter(Boolean).join('. ');
  const swipe = useSwipe((delta) => go(index + delta), index > 0, index + 1 < dish.steps.length);
  const lang = locale === 'zh' ? 'zh-CN' : 'en-US';
  const content = useRef<HTMLDivElement>(null);
  useLayoutEffect(() => {
    content.current?.closest('dialog')?.scrollTo(0, 0);
  }, [phase, index]);
  useEffect(() => {
    if (phase === 'guide' && read) speak(spoken, lang);
    return stopSpeaking;
  }, [phase, read, spoken, lang]);
  useEffect(() => {
    const pause = () => {
      if (document.hidden) {
        stopSpeaking();
      }
    };
    document.addEventListener('visibilitychange', pause);
    return () => document.removeEventListener('visibilitychange', pause);
  }, []);
  function go(idx: number) {
    setProgress({ dish, index: idx });
  }
  function start() {
    if (
      progress &&
      !same &&
      !window.confirm(t('Replace your current cooking progress?', '替换当前的烹饪进度吗？'))
    )
      return;
    if (!same || progress.index !== index) go(0);
    setPhase('guide');
  }
  useEffect(() => {
    if (props.autoStart && !started.current) {
      started.current = true;
      start();
    }
  }, [props.autoStart]);
  async function respond(liked: boolean) {
    rate(liked);
    setRating(liked);
    reply(t('Thanks for sharing!', '谢谢你的反馈！'));
    if (!online) return;
    try {
      const result = await cookingFeedback(dish.name, liked, locale);
      reply([result.praise, result.improvement, result.nextSuggestion].join(' '));
    } catch {
      reply(t('Rating saved. Feedback unavailable.', '已保存评价，暂时无法获取点评。'));
    }
  }
  async function watch() {
    try {
      const { video } = await matchRecipeVideo(dish.name);
      if (!video) throw new Error();
      setVideo(video.videoUrl);
    } catch {
      setVideoError(true);
    }
  }
  return (
    <Modal close={close} label={t(dish.name)}>
      <div ref={content}>
        {phase === 'detail' ? (
          <div className="recipe-detail">
            <div className="recipe-cover">
              <img className="detail-photo" src={dishPhoto(dish)} alt="" />
              <Save actions={actions} dish={dish} />
            </div>
            <div className="inside">
              <h2>{t(dish.name)}</h2>
              <div className="recipe-meta">
                <Facts dish={dish} t={t} hideServings />
                <div className="serving-picker">
                  <button
                    aria-label={t('Fewer servings', '减少份数')}
                    disabled={servings <= 1}
                    onClick={() => adjust(-1)}
                  >
                    <Minus size={18} weight="bold" />
                  </button>
                  <span aria-live="polite">
                    {servings} {servings === 1 ? t('serving', '人份') : t('servings', '人份')}
                  </span>
                  <button
                    aria-label={t('More servings', '增加份数')}
                    disabled={servings >= Math.max(12, base)}
                    onClick={() => adjust(1)}
                  >
                    <Plus size={18} weight="bold" />
                  </button>
                </div>
              </div>
              <div className="recipe-actions">
                <button
                  disabled={added || !dish.ingredients.length}
                  onClick={() => {
                    props.shopping.addDish(dish, servings);
                    setAdded(true);
                  }}
                >
                  {added ? <Check size={21} weight="bold" /> : <List size={21} />}
                  <span aria-live="polite">
                    {added ? t('Added to list', '已加入清单') : t('Add to shopping', '加入购物清单')}
                  </span>
                </button>
                <button onClick={() => props.ask(dish)}>
                  <ChatCircleDots size={21} weight="duotone" />
                  {t('Ask Murphy', '问问墨菲')}
                </button>
              </div>
              <section className="recipe-prep">
                <h3>{t('Before you start', '开始之前')}</h3>
                <p>
                  <HandPalm size={21} weight="fill" />
                  {t(
                    'Wash your hands. Check ingredients and labels with a grown-up.',
                    '洗净双手，和大人一起检查食材和标签。',
                  )}
                </p>
                {dish.avoid.length > 0 && (
                  <p>
                    {t('Check for', '留意过敏原')} · {dish.avoid.map((a) => t(a)).join(' / ')}
                  </p>
                )}
                {dish.tools && (
                  <p>
                    {t('Kitchen tools', '厨具')} · {t(dish.tools)}
                  </p>
                )}
                {dish.remote && (
                  <p>{t('Review all generated steps with a grown-up.', '和大人一起检查每个生成的步骤。')}</p>
                )}
                {dish.warnings?.map((note, i) => (
                  <p key={i}>{note}</p>
                ))}
              </section>
              {online &&
                ['番茄炒蛋', '凉拌手撕鸡'].includes(dish.name.replace(/\s/g, '')) &&
                (video ? (
                  <video controls playsInline src={video} />
                ) : (
                  <button className="link" onClick={watch}>
                    {videoError ? t('Try again', '重试') : t('Watch video', '观看视频')}
                  </button>
                ))}
              <h3>{t('You’ll need', '所需食材')}</h3>
              {dish.ingredients.map((item, i) => (
                <button
                  key={i}
                  className="ingredient row"
                  aria-pressed={checked.includes(i)}
                  onClick={() => tick(checked.includes(i) ? checked.filter((j) => j !== i) : [...checked, i])}
                >
                  <span>{checked.includes(i) && <Check size={16} />}</span>
                  {t(item.name)}
                  <small>{scaledQuantity(item.quantity, servings / base, t)}</small>
                </button>
              ))}
              {servings !== base && (
                <p className="recipe-scaling-note">
                  {t(
                    'Only numeric amounts change. Check other quantities and the original steps with a grown-up.',
                    '只换算了可识别的用量。请与大人一起核对其他用量和烹饪步骤。',
                  )}
                </p>
              )}
              <h3>{t('Directions', '做法')}</h3>
              {dish.steps.map((s, i) => (
                <div key={i}>
                  <h4>
                    {i + 1}. {t(s.title)}
                  </h4>
                  <Instructions step={s} t={t} />
                </div>
              ))}
              {dish.fact && <p className="note">{t(dish.fact)}</p>}
            </div>
            <footer>
              <button className="primary" onClick={start}>
                {same ? t('Continue cooking', '继续烹饪') : t('Start cooking', '开始烹饪')}
              </button>
            </footer>
          </div>
        ) : phase === 'done' ? (
          <div className="inside complete">
            <Star weight="duotone" />
            <h2>{t('You did it!', '你做到了！')}</h2>
            <p>{t(dish.name)}</p>
            <h3>{t('Would you make this again?', '你想再做一次吗？')}</h3>
            <div className="chips">
              {[true, false].map((like) => (
                <button
                  key={String(like)}
                  disabled={rating !== undefined}
                  aria-pressed={rating === like}
                  onClick={() => respond(like)}
                >
                  {like ? t('Love it', '喜欢') : t('Not for us', '不太喜欢')}
                </button>
              ))}
            </div>
            <p role="status">{feedback}</p>
            <button className="primary" onClick={close}>
              {t('Done', '完成')}
            </button>
          </div>
        ) : (
          <div className="inside guide">
            <div className="row">
              <button className="link" onClick={close}>
                {t('Pause', '暂停')}
              </button>
              <strong>
                {t('Step', '步骤')} {index + 1} / {dish.steps.length}
              </strong>
              <button
                className="circle"
                aria-label={t('Read step aloud', '朗读步骤')}
                onClick={() => speak(spoken, lang)}
              >
                <SpeakerHigh size={24} weight="duotone" />
              </button>
            </div>
            <div
              className="cook-progress"
              role="progressbar"
              aria-label={t('Cooking progress', '烹饪进度')}
              aria-valuemin={0}
              aria-valuemax={dish.steps.length}
              aria-valuenow={index + 1}
            >
              <span style={{ transform: `scaleX(${(index + 1) / dish.steps.length})` }} />
            </div>
            <div className="step-deck" {...swipe}>
              {[-1, 0, 1].map((offset) => {
                const item = dish.steps[index + offset];
                if (!item) return null;
                const current = offset === 0;
                return (
                  <div
                    key={index + offset}
                    className={current ? 'slide step-story' : 'slide'}
                    style={slideStyle(offset, 16)}
                    aria-hidden={!current}
                    inert={!current}
                  >
                    {item.image && (
                      <img
                        className={current ? 'step-photo' : undefined}
                        src={photo(item.image)}
                        alt=""
                        draggable={false}
                      />
                    )}
                    <h2>{t(item.title)}</h2>
                    <Instructions step={item} t={t} />
                    {item.tip && <p>{t(item.tip)}</p>}
                  </div>
                );
              })}
            </div>
            {step.seconds && (
              <Timer
                deadline={progress?.deadline}
                seconds={step.seconds}
                t={t}
                set={(deadline) => setProgress({ dish, index, deadline })}
              />
            )}
            <Question key={`question-${index}`} {...props} />
            <div className="between">
              <button
                className="circle"
                aria-label={t('Back', '上一步')}
                disabled={!index}
                onClick={() => go(index - 1)}
              >
                <ArrowLeft size={22} weight="bold" />
              </button>
              {index === dish.steps.length - 1 ? (
                <button
                  className="primary"
                  onClick={() => {
                    setPhase('done');
                    finish();
                  }}
                >
                  {t('Finish', '完成烹饪')}
                  <Check weight="bold" size={21} />
                </button>
              ) : (
                <button className="primary" onClick={() => go(index + 1)}>
                  {t('Next step', '下一步')}
                  <ArrowRight size={21} weight="bold" />
                </button>
              )}
            </div>
          </div>
        )}
      </div>
    </Modal>
  );
}
