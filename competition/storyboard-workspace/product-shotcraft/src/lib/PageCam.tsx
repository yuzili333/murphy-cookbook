import React from 'react';
import {Easing, Img, interpolate, staticFile, useCurrentFrame} from 'remotion';

export type CamKey = {frame: number; cx: number; cy: number; zoom: number};

const lerp = (a: number, b: number, t: number) => a + (b - a) * t;

/**
 * Stable-device adaptation of Shotcraft's PageCam. Only the real iPad screen
 * texture moves; the simulator bezel is composited separately and never moves.
 */
export const PageCam: React.FC<{
  src: string;
  keys: CamKey[];
  viewport: {x: number; y: number; width: number; height: number};
  image: {width: number; height: number};
  sourceViewport: {x: number; y: number; width: number; height: number};
}> = ({src, keys, viewport, image, sourceViewport}) => {
  const frame = useCurrentFrame();
  let a = keys[0];
  let b = keys[keys.length - 1];
  for (let i = 0; i < keys.length - 1; i++) {
    if (frame >= keys[i].frame && frame <= keys[i + 1].frame) {
      a = keys[i];
      b = keys[i + 1];
      break;
    }
  }
  const t = a.frame === b.frame ? 1 : interpolate(frame, [a.frame, b.frame], [0, 1], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
    easing: Easing.bezier(0.33, 0, 0.15, 1),
  });
  const cx = lerp(a.cx, b.cx, t);
  const cy = lerp(a.cy, b.cy, t);
  const zoom = lerp(a.zoom, b.zoom, t);
  const fitX = viewport.width / sourceViewport.width;
  const fitY = viewport.height / sourceViewport.height;
  const mappedWidth = image.width * fitX * zoom;
  const mappedHeight = image.height * fitY * zoom;
  const left = viewport.width / 2 - cx * fitX * zoom;
  const top = viewport.height / 2 - cy * fitY * zoom;

  return (
    <div style={{position: 'absolute', ...viewport, overflow: 'hidden', borderRadius: 42, background: '#fffdf7'}}>
      <Img
        src={staticFile(src)}
        style={{
          position: 'absolute',
          left,
          top,
          width: mappedWidth,
          height: mappedHeight,
          maxWidth: 'none',
          objectFit: 'fill',
        }}
      />
    </div>
  );
};
