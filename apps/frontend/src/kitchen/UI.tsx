import { useEffect, useRef, useState, type ReactNode } from 'react';
import { ArrowLeft, ArrowRight, Clock, Heart, Users, X } from '@phosphor-icons/react';
import { dishPhoto, type Dish, type Translate } from './data';

export function Logo() {
  return <img className="wordmark" src={import.meta.env.BASE_URL + 'brand/wordmark.png'} alt="Murphy" />;
}
export function Modal({ children, close, label }: { children: ReactNode; close: () => void; label: string }) {
  const ref = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const dialog = ref.current!;
    dialog.showModal();
    return () => dialog.close();
  }, []);
  return (
    <dialog
      ref={ref}
      aria-label={label}
      onCancel={(e) => {
        e.preventDefault();
        close();
      }}
      onClick={(e) => {
        if (e.target === e.currentTarget) close();
      }}
    >
      <div className="dialog-body">
        <button
          type="button"
          aria-label={document.documentElement.lang === 'en' ? 'Close' : '关闭'}
          className="circle close"
          onClick={close}
        >
          <X size={22} />
        </button>
        {children}
      </div>
    </dialog>
  );
}
export function Facts({
  dish,
  t,
  short = false,
  hideServings = false,
}: {
  dish: Dish;
  t: Translate;
  short?: boolean;
  hideServings?: boolean;
}) {
  const servings = dish.selectedServings ?? dish.servings ?? (dish.remote ? dish.remote.servings : 2);
  const medium = dish.remote
    ? dish.remote.difficulty === 'medium'
    : dish.steps.filter((s) => s.parentAction).length > 1;
  return (
    <div className="facts">
      <span>
        <Clock />
        {dish.minutes} {t('min', '分钟')}
      </span>
      {!short && (
        <>
          {!hideServings && servings != null && (
            <span>
              <Users />
              {t(servings === 1 ? '1 serving' : `${servings} servings`, `${servings} 人份`)}
            </span>
          )}
          <span>
            {dish.remote?.difficulty === 'hard'
              ? t('Hard', '困难')
              : medium
                ? t('Medium', '中等')
                : t('Easy', '简单')}
          </span>
        </>
      )}
    </div>
  );
}
export type Actions = { t: Translate; saved: Dish[]; open: (d: Dish) => void; toggle: (d: Dish) => void };
export function Save({ dish, actions }: { dish: Dish; actions: Actions }) {
  const yes = actions.saved.some((item) => item.id === dish.id);
  return (
    <button
      className="circle save"
      aria-pressed={yes}
      aria-label={
        (yes ? actions.t('Unsave', '取消收藏') : actions.t('Save', '收藏')) + ' ' + actions.t(dish.name)
      }
      onClick={() => actions.toggle(dish)}
    >
      <Heart weight={yes ? 'fill' : 'duotone'} size={23} />
    </button>
  );
}
export function Cards({ list, actions }: { list: Dish[]; actions: Actions }) {
  const { t, open } = actions;
  return (
    <div className="cards">
      {list.map((d) => (
        <article key={d.id}>
          <button className="card" onClick={() => open(d)}>
            <img loading="lazy" src={dishPhoto(d)} alt="" />
            <strong>{t(d.name)}</strong>
            <Facts dish={d} t={t} short />
          </button>
          <Save dish={d} actions={actions} />
        </article>
      ))}
    </div>
  );
}
export function Shelf({ title, list, actions }: { title: string; list: Dish[]; actions: Actions }) {
  const [start, setStart] = useState(0);
  if (!list.length) return null;
  const visible = Array.from({ length: Math.min(4, list.length) }, (_, i) => list[(start + i) % list.length]);
  return (
    <section className="shelf">
      <div className="between">
        <h2>{title}</h2>
        {list.length > 4 && (
          <div className="row">
            <button
              className="outline circle"
              aria-label={actions.t('Previous recipes', '上一组')}
              onClick={() => setStart((start + list.length - 4) % list.length)}
            >
              <ArrowLeft />
            </button>
            <button
              className="outline circle"
              aria-label={actions.t('Next recipes', '下一组')}
              onClick={() => setStart((start + 4) % list.length)}
            >
              <ArrowRight />
            </button>
          </div>
        )}
      </div>
      <Cards list={visible} actions={actions} />
    </section>
  );
}
