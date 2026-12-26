import { useRef, type MouseEvent, type PointerEvent } from 'react';

// Keep pointer samples out of React state. Only a committed change turns the page.
export function useSwipe(turn: (delta: number) => void, back: boolean, next: boolean) {
  const gesture = useRef<{
    id: number;
    x: number;
    y: number;
    time: number;
    width: number;
    dragging: boolean;
    reduced: boolean;
  } | null>(null);
  const suppressClick = useRef(false);

  function release(event: PointerEvent<HTMLElement>) {
    const start = gesture.current;
    if (!start || start.id !== event.pointerId) return;
    gesture.current = null;
    const surface = event.currentTarget;
    surface.removeAttribute('data-dragging');
    surface.style.removeProperty('--drag-x');
    if (!start.dragging || event.type !== 'pointerup') return;
    const dx = event.clientX - start.x;
    const elapsed = Math.max(1, event.timeStamp - start.time);
    const threshold = Math.min(88, start.width * 0.18);
    if (Math.abs(dx) < threshold && !(Math.abs(dx) > 24 && Math.abs(dx) / elapsed > 0.5)) return;
    if (dx < 0 ? next : back) turn(dx < 0 ? 1 : -1);
  }

  return {
    onPointerDown(event: PointerEvent<HTMLElement>) {
      if (!event.isPrimary || event.button !== 0) return;
      suppressClick.current = false;
      if (!back && !next) return;
      gesture.current = {
        id: event.pointerId,
        x: event.clientX,
        y: event.clientY,
        time: event.timeStamp,
        width: event.currentTarget.clientWidth,
        dragging: false,
        reduced: matchMedia('(prefers-reduced-motion: reduce)').matches,
      };
    },
    onPointerMove(event: PointerEvent<HTMLElement>) {
      const start = gesture.current;
      if (!start || start.id !== event.pointerId) return;
      const surface = event.currentTarget;
      const dx = event.clientX - start.x;
      if (!start.dragging) {
        if (!(event.buttons & 1)) {
          gesture.current = null;
          return;
        }
        const dy = event.clientY - start.y;
        if (Math.max(Math.abs(dx), Math.abs(dy)) < 7) return;
        if (Math.abs(dx) <= Math.abs(dy)) {
          gesture.current = null;
          return;
        }
        start.dragging = true;
        suppressClick.current = true;
        surface.setPointerCapture(event.pointerId);
        surface.dataset.dragging = 'true';
      }
      if (start.reduced) return;
      const distance = Math.max(-start.width, Math.min(start.width, dx));
      const offset = (dx < 0 ? next : back) ? distance : distance * 0.12;
      surface.style.setProperty('--drag-x', offset + 'px');
    },
    onPointerUp: release,
    onPointerCancel: release,
    onLostPointerCapture(event: PointerEvent<HTMLElement>) {
      // A touch starts captured by the child. Transferring it to the surface
      // also bubbles a lostpointercapture from that child.
      if (event.target === event.currentTarget) release(event);
    },
    onClickCapture(event: MouseEvent<HTMLElement>) {
      if (suppressClick.current && event.detail) {
        event.preventDefault();
        event.stopPropagation();
      }
      suppressClick.current = false;
    },
  };
}

export function slideStyle(offset: number, gap = 0) {
  return { transform: `translate3d(calc(${offset * 100}% + ${offset * gap}px + var(--drag-x, 0px)), 0, 0)` };
}
