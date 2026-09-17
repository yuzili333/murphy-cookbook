// Adapted local copy of video-shotcraft/assets/lib/PageCam.tsx.
// This information-dense diagram uses its flat, page-space camera branch:
// no perspective tilt, so Chinese labels retain their original geometry.
import React from 'react';
import { AbsoluteFill, Easing, Img, interpolate, staticFile, useCurrentFrame } from 'remotion';

export type CamKey = { frame: number; cx: number; cy: number; zoom: number };
export const camEase = Easing.inOut(Easing.cubic);

const mix = (a: number, b: number, t: number) => a + (b - a) * t;

export const sampleCam = (frame: number, keys: CamKey[]) => {
  let a = keys[0];
  let b = keys[keys.length - 1];
  for (let index = 0; index < keys.length - 1; index++) {
    if (frame >= keys[index].frame && frame <= keys[index + 1].frame) {
      a = keys[index];
      b = keys[index + 1];
      break;
    }
  }
  const t = a.frame === b.frame ? 1 : interpolate(frame, [a.frame, b.frame], [0, 1], {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
    easing: camEase,
  });
  return { cx: mix(a.cx, b.cx, t), cy: mix(a.cy, b.cy, t), zoom: mix(a.zoom, b.zoom, t) };
};

export const PageCam: React.FC<{
  src: string;
  pageH: number;
  keys: CamKey[];
  children?: React.ReactNode;
  frame?: number;
  blur?: number;
}> = ({ src, pageH, keys, children, frame: frameProp, blur = 0 }) => {
  const ownFrame = useCurrentFrame();
  const { cx, cy, zoom } = sampleCam(frameProp ?? ownFrame, keys);
  return (
    <AbsoluteFill style={{ overflow: 'hidden', backgroundColor: '#030711' }}>
      <div style={{
        position: 'absolute', width: 1920, height: pageH,
        transform: `translate(${960 - cx * zoom}px, ${540 - cy * zoom}px) scale(${zoom})`,
        transformOrigin: '0 0',
        filter: blur > 0 ? `blur(${blur}px)` : undefined,
      }}>
        <Img src={staticFile(src)} style={{ position: 'absolute', width: 1920, height: pageH }} />
        {children}
      </div>
    </AbsoluteFill>
  );
};
