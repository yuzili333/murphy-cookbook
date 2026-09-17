import React from 'react';
import { AbsoluteFill, Audio, Easing, interpolate, Sequence, staticFile, useCurrentFrame } from 'remotion';
import layout from './layout.json';
import { PageCam, sampleCam, type CamKey } from './PageCam';

type NodeID = 'chat' | 'input' | 'confirm' | 'recommend' | 'recipe';
type EdgeID = 'chat-input' | 'input-confirm' | 'confirm-recommend' | 'recommend-recipe';
type Point = [number, number];

const NODES: NodeID[] = ['chat', 'input', 'confirm', 'recommend', 'recipe'];
const EDGES: EdgeID[] = ['chat-input', 'input-confirm', 'confirm-recommend', 'recommend-recipe'];
const EDGE_WINDOWS: [number, number][] = [[73, 96], [132, 155], [192, 215], [252, 275]];
const TOUCH_FRAMES = [42, 98, 158, 218, 278];
const PAGE_H = layout.pageH;

const SHOTS = {
  chat: { from: 0, until: 90 },
  input: { from: 90, until: 150 },
  confirm: { from: 150, until: 210 },
  recommend: { from: 210, until: 270 },
  recipe: { from: 270, until: 360 },
} as const;

type SoundCue = { from: number; src: string; volume: number; durationInFrames?: number };
// 每条音效的入点都相对它所对应的镜头起点，并扣除实测的源文件前置静音及 AAC 出轨滞后。
const SFX: SoundCue[] = [
  { from: SHOTS.chat.from + 36, src: 'click-camera.mp3', volume: 0.30 }, // 对话框触达 f42
  { from: SHOTS.chat.from + 66, src: 'sweep-short.mp3', volume: 0.32 }, // 对话 → 输入，信号 f73 起
  { from: SHOTS.input.from + 2, src: 'click-camera.mp3', volume: 0.27 }, // 输入框触达 f98
  { from: SHOTS.input.from + 38, src: 'wind-woosh-throw.mp3', volume: 0.23 }, // 输入 → 确认，信号 f132 起
  { from: SHOTS.confirm.from + 2, src: 'click-camera.mp3', volume: 0.25 }, // 确认框触达 f158
  { from: SHOTS.confirm.from + 34, src: 'sweep-short.mp3', volume: 0.29 }, // 确认 → 推荐，信号 f192 起
  { from: SHOTS.recommend.from + 2, src: 'click-camera.mp3', volume: 0.26 }, // 推荐框触达 f218
  { from: SHOTS.recommend.from + 38, src: 'wind-woosh-throw.mp3', volume: 0.23 }, // 推荐 → 卡片，信号 f252 起
  { from: SHOTS.recipe.from + 2, src: 'click-camera.mp3', volume: 0.30 }, // 菜谱卡片触达 f278
  { from: SHOTS.recipe.from + 20, src: 'sparkle-touch.mp3', volume: 0.18, durationInFrames: 70 }, // 五节点连接完成的余韵
];

const center = (id: NodeID) => {
  const box = layout.nodes[id];
  return { x: box.x + box.w / 2, y: box.y + box.h / 2 };
};

const CAM_KEYS: CamKey[] = [
  { frame: 0, cx: 870, cy: 525, zoom: 0.98 },
  { frame: 42, cx: center('chat').x, cy: 440, zoom: 2.85 },
  { frame: 68, cx: center('chat').x, cy: 440, zoom: 2.85 },
  { frame: 97, cx: center('input').x, cy: 440, zoom: 2.85 },
  { frame: 126, cx: center('input').x, cy: 440, zoom: 2.85 },
  { frame: 157, cx: center('confirm').x, cy: 440, zoom: 2.85 },
  { frame: 186, cx: center('confirm').x, cy: 440, zoom: 2.85 },
  { frame: 217, cx: center('recommend').x, cy: 440, zoom: 2.85 },
  { frame: 246, cx: center('recommend').x, cy: 440, zoom: 2.85 },
  { frame: 277, cx: center('recipe').x, cy: 440, zoom: 2.85 },
  { frame: 307, cx: center('recipe').x, cy: 440, zoom: 2.85 },
  { frame: 326, cx: 815, cy: 440, zoom: 1.27 },
  { frame: 359, cx: 815, cy: 440, zoom: 1.27 },
];

const TARGETS = NODES.map((id) => {
  const box = layout.nodes[id];
  return { x: box.x + box.w * 0.76, y: box.y + box.h * 0.2 };
});

const CUES = [
  { at: 0, until: 90, text: '从对话开始' },
  { at: 90, until: 150, text: '文字、语音或照片输入食材' },
  { at: 150, until: 210, text: '核对食材，删除或补充' },
  { at: 210, until: 270, text: '确认后请求菜谱推荐' },
  { at: 270, until: 360, text: '在卡片中查看适龄与烹饪信息' },
];

const progress = (frame: number, from: number, to: number) => interpolate(frame, [from, to], [0, 1], {
  extrapolateLeft: 'clamp', extrapolateRight: 'clamp', easing: Easing.linear,
});
const eased = (frame: number, from: number, to: number) => interpolate(frame, [from, to], [0, 1], {
  extrapolateLeft: 'clamp', extrapolateRight: 'clamp', easing: Easing.inOut(Easing.cubic),
});

const parsePoints = (text: string): Point[] => text.split(';').map((item) => {
  const [x, y] = item.split(',').map(Number);
  return [x, y];
});

const routeTip = (points: Point[], p: number): Point => {
  const lengths = points.slice(1).map((next, index) => Math.hypot(next[0] - points[index][0], next[1] - points[index][1]));
  const total = lengths.reduce((sum, value) => sum + value, 0);
  let distance = Math.max(0, Math.min(1, p)) * total;
  for (let index = 0; index < lengths.length; index++) {
    if (distance <= lengths[index] || index === lengths.length - 1) {
      const t = lengths[index] === 0 ? 0 : distance / lengths[index];
      return [
        points[index][0] + (points[index + 1][0] - points[index][0]) * t,
        points[index][1] + (points[index + 1][1] - points[index][1]) * t,
      ];
    }
    distance -= lengths[index];
  }
  return points[points.length - 1];
};

const stepAt = (frame: number) => frame < 90 ? 0 : frame < 150 ? 1 : frame < 210 ? 2 : frame < 270 ? 3 : 4;

const cursorAt = (frame: number) => {
  const starts = [0, 68, 126, 186, 246];
  const ends = [42, 97, 157, 217, 277];
  if (frame <= ends[0]) {
    const t = eased(frame, starts[0], ends[0]);
    return { x: 870 + (TARGETS[0].x - 870) * t, y: 525 + (TARGETS[0].y - 525) * t };
  }
  for (let index = 1; index < TARGETS.length; index++) {
    if (frame >= starts[index] && frame <= ends[index]) {
      const t = eased(frame, starts[index], ends[index]);
      return {
        x: TARGETS[index - 1].x + (TARGETS[index].x - TARGETS[index - 1].x) * t,
        y: TARGETS[index - 1].y + (TARGETS[index].y - TARGETS[index - 1].y) * t,
      };
    }
  }
  return TARGETS[stepAt(frame)];
};

const FlowOverlay: React.FC<{ frame: number }> = ({ frame }) => {
  const vb = layout.svg.viewBox.split(' ').map(Number);
  return (
    <svg viewBox={`0 0 ${vb[2]} ${vb[3]}`} width={layout.svg.w} height={layout.svg.h} style={{
      position: 'absolute', left: layout.svg.x, top: layout.svg.y, overflow: 'visible', pointerEvents: 'none',
    }}>
      {EDGES.map((id, index) => {
        const edge = layout.edges[id];
        const [from, to] = EDGE_WINDOWS[index];
        const p = progress(frame, from, to);
        const active = p > 0 && p < 1;
        const tip = routeTip(parsePoints(edge.points), p);
        return <g key={id}>
          {p > 0 && <path d={edge.d} fill="none" stroke="#2dd4bf" strokeWidth={6} opacity={active ? 0.24 : 0.10} pathLength={1} strokeDasharray="1" strokeDashoffset={1 - p} strokeLinecap="round" />}
          {p > 0 && <path d={edge.d} fill="none" stroke="#b8fff0" strokeWidth={2.5} opacity={active ? 0.95 : 0.60} pathLength={1} strokeDasharray="1" strokeDashoffset={1 - p} strokeLinecap="round" />}
          {active && <circle cx={tip[0]} cy={tip[1]} r={5.5} fill="#b8fff0" style={{ filter: 'drop-shadow(0 0 5px #2dd4bf)' }} />}
        </g>;
      })}
    </svg>
  );
};

const NodeFocus: React.FC<{ frame: number }> = ({ frame }) => {
  const activeIndex = stepAt(frame);
  return <>
    {NODES.map((id, index) => {
      const box = layout.nodes[id];
      const isActive = index === activeIndex;
      const touched = frame >= TOUCH_FRAMES[index];
      return <div key={id} style={{
        position: 'absolute', left: box.x - 2, top: box.y - 2, width: box.w + 4, height: box.h + 4,
        boxSizing: 'border-box', borderRadius: 10, pointerEvents: 'none',
        border: `2px solid ${id === 'recommend' ? '#5eead4' : '#67e8f9'}`,
        opacity: isActive ? 0.98 : touched ? 0.4 : 0,
        boxShadow: isActive ? '0 0 24px #2dd4bf88, inset 0 0 12px #2dd4bf30' : 'none',
      }} />;
    })}
  </>;
};

const GuideCursor: React.FC<{ frame: number }> = ({ frame }) => {
  const { x, y } = cursorAt(frame);
  const { zoom } = sampleCam(frame, CAM_KEYS);
  const touch = TOUCH_FRAMES.find((at) => frame >= at && frame < at + 14);
  const ripple = touch === undefined ? 0 : progress(frame, touch, touch + 14);
  const visible = interpolate(frame, [10, 22, 295, 307], [0, 1, 1, 0], { extrapolateLeft: 'clamp', extrapolateRight: 'clamp' });
  return <>
    {touch !== undefined && <div style={{
      position: 'absolute', left: x, top: y, width: 28, height: 28, borderRadius: '50%',
      border: '2px solid #b8fff0', transform: `translate(-50%, -50%) scale(${(0.3 + ripple * 1.6) / zoom})`,
      opacity: (1 - ripple) * 0.85, pointerEvents: 'none',
    }} />}
    <svg viewBox="0 0 24 24" style={{
      position: 'absolute', left: x, top: y, width: 28, height: 28,
      transform: `scale(${1 / zoom})`, transformOrigin: '0 0', opacity: visible,
      filter: 'drop-shadow(0 4px 6px #000b)', pointerEvents: 'none',
    }}>
      <path d="M4 2 L4 19 L9 14.4 L12.2 21.5 L15.4 20 L12.2 13 L19 12.6 Z" fill="#f5fbff" stroke="#07101e" strokeWidth="1.1" />
    </svg>
  </>;
};

const Caption: React.FC<{ frame: number }> = ({ frame }) => {
  const cue = CUES.find((item) => frame >= item.at && frame < item.until) ?? CUES[CUES.length - 1];
  const local = frame - cue.at;
  const fadeIn = progress(local, 0, 12);
  const fadeOut = 1 - (cue.at === SHOTS.recipe.from ? progress(frame, 307, 326) : progress(frame, cue.until - 12, cue.until));
  return <div style={{
    position: 'absolute', left: 124, right: 124, bottom: 58, display: 'flex', justifyContent: 'center',
    opacity: Math.min(fadeIn, fadeOut), pointerEvents: 'none',
  }}>
    <div style={{
      borderRadius: 18, border: '1px solid #29415f', background: 'rgba(7,16,30,.88)',
      padding: '24px 34px', color: '#f5fbff', font: '600 60px/1.3 ui-sans-serif, system-ui, sans-serif',
      boxShadow: '0 18px 50px #0009',
    }}><span style={{ color: '#2dd4bf', marginRight: 24 }}>●</span>{cue.text}</div>
  </div>;
};

const FinalFocusCurtain: React.FC<{ frame: number }> = ({ frame }) => {
  const opacity = progress(frame, 315, 326);
  const grid = 'linear-gradient(#17294350 1px, transparent 1px), linear-gradient(90deg, #17294350 1px, transparent 1px)';
  return <AbsoluteFill style={{ opacity, pointerEvents: 'none' }}>
    <div style={{ position: 'absolute', inset: '0 0 auto', height: 420,
      backgroundColor: '#030711', backgroundImage: grid, backgroundSize: '84px 84px',
      borderBottom: '1px solid #263d57' }} />
    <div style={{ position: 'absolute', inset: '640px 0 0',
      backgroundColor: '#030711', backgroundImage: grid, backgroundSize: '84px 84px',
      borderTop: '1px solid #263d57' }} />
    <div style={{ position: 'absolute', left: 122, top: 265, color: '#9eb0c7',
      font: '600 34px/1.3 ui-monospace, monospace', letterSpacing: '0.04em' }}>
      MURPHY COOKBOOK / iPad USER FLOW
    </div>
    <div style={{ position: 'absolute', left: 122, top: 768, color: '#9eb0c7',
      font: '500 34px/1.4 ui-sans-serif, system-ui, sans-serif' }}>
      对话界面 → 输入食材 → 确认食材 → 推荐菜谱 → 菜谱卡片
    </div>
  </AbsoluteFill>;
};

export const MurphyFlowVideo: React.FC<{ bgm: boolean }> = ({ bgm }) => {
  const frame = useCurrentFrame();
  const opacity = progress(frame, 0, 18);
  const blur = (1 - opacity) * 5;
  return <AbsoluteFill style={{ background: '#030711', overflow: 'hidden' }}>
    <div style={{ opacity }}>
      <PageCam src="textures/diagram-full.png" pageH={PAGE_H} keys={CAM_KEYS} frame={frame} blur={blur}>
        <FlowOverlay frame={frame} />
        <NodeFocus frame={frame} />
        <GuideCursor frame={frame} />
      </PageCam>
    </div>
    <AbsoluteFill style={{ background: 'radial-gradient(ellipse at 50% 46%, transparent 52%, #0307118a 100%)', pointerEvents: 'none' }} />
    <FinalFocusCurtain frame={frame} />
    <Caption frame={frame} />
    {bgm && <Audio src={staticFile('audio/house-vibez.mp3')} volume={(f) => interpolate(f, [0, 30, 322, 359], [0, 0.18, 0.18, 0], {
      extrapolateLeft: 'clamp', extrapolateRight: 'clamp',
    })} />}
    {SFX.map((cue, index) => <Sequence key={`${cue.src}-${index}`} from={cue.from} durationInFrames={cue.durationInFrames ?? 80}>
      <Audio src={staticFile(`audio/${cue.src}`)} volume={cue.volume} />
    </Sequence>)}
  </AbsoluteFill>;
};
