import React from 'react';
import {
  AbsoluteFill,
  Audio,
  Img,
  interpolate,
  OffthreadVideo,
  Sequence,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from 'remotion';
import {NARRATION, SFX, SHOTS, type Shot, type ShotId} from './timeline';

const ACCENT = '#b7314c';
const GOLD = '#d8a94a';
const INK = '#392922';
const FONT = '-apple-system, BlinkMacSystemFont, "PingFang SC", "Microsoft YaHei", sans-serif';

const clamp = (value: number, min = 0, max = 1) => Math.max(min, Math.min(max, value));
const progress = (frame: number, start: number, end: number) => clamp((frame - start) / (end - start));
const easeOut = (t: number) => 1 - Math.pow(1 - t, 3);

const Stage: React.FC<{children: React.ReactNode; warm?: boolean}> = ({children, warm = true}) => (
  <AbsoluteFill
    style={{
      background: warm
        ? 'radial-gradient(circle at 50% 42%, #fffdf8 0%, #f3e8d7 58%, #dbc8ad 100%)'
        : '#fbf6eb',
      overflow: 'hidden',
      fontFamily: FONT,
      color: INK,
    }}
  >
    <div
      style={{
        position: 'absolute',
        inset: 0,
        backgroundImage:
          'linear-gradient(rgba(104,74,55,.035) 1px, transparent 1px), linear-gradient(90deg, rgba(104,74,55,.035) 1px, transparent 1px)',
        backgroundSize: '64px 64px',
        maskImage: 'linear-gradient(to bottom, transparent, black 18%, black 82%, transparent)',
      }}
    />
    {children}
  </AbsoluteFill>
);

const DeviceVideo: React.FC<{
  src: string;
  scale?: number;
  opacity?: number;
  x?: number;
  y?: number;
  dim?: number;
}> = ({src, scale = 1, opacity = 1, x = 0, y = 0, dim = 0}) => (
  <div
    style={{
      position: 'absolute',
      left: '50%',
      top: '50%',
      width: 1120,
      height: 930,
      transform: `translate(-50%, -50%) translate(${x}px, ${y}px) scale(${scale})`,
      filter: `drop-shadow(0 28px 45px rgba(58,35,20,.28)) brightness(${1 - dim})`,
      opacity,
      transformOrigin: 'center',
    }}
  >
    <OffthreadVideo src={staticFile(src)} muted style={{width: '100%', height: '100%', objectFit: 'contain'}} />
  </div>
);

const FocusBox: React.FC<{x: number; y: number; w: number; h: number; alpha?: number; color?: string}> = ({
  x,
  y,
  w,
  h,
  alpha = 1,
  color = ACCENT,
}) => (
  <div
    style={{
      position: 'absolute',
      left: x,
      top: y,
      width: w,
      height: h,
      border: `5px solid ${color}`,
      borderRadius: 22,
      boxShadow: `0 0 0 6px rgba(255,255,255,.7), 0 16px 40px rgba(183,49,76,.28)`,
      opacity: alpha,
      pointerEvents: 'none',
    }}
  />
);

const CornerReticle: React.FC<{x: number; y: number; w: number; h: number; alpha: number}> = ({x, y, w, h, alpha}) => {
  const corners = [
    {left: 0, top: 0, borderLeft: `5px solid ${ACCENT}`, borderTop: `5px solid ${ACCENT}`},
    {right: 0, top: 0, borderRight: `5px solid ${ACCENT}`, borderTop: `5px solid ${ACCENT}`},
    {left: 0, bottom: 0, borderLeft: `5px solid ${ACCENT}`, borderBottom: `5px solid ${ACCENT}`},
    {right: 0, bottom: 0, borderRight: `5px solid ${ACCENT}`, borderBottom: `5px solid ${ACCENT}`},
  ];
  return (
    <div style={{position: 'absolute', left: x, top: y, width: w, height: h, opacity: alpha}}>
      {corners.map((style, index) => (
        <div key={index} style={{position: 'absolute', width: 34, height: 34, ...style}} />
      ))}
    </div>
  );
};

const Hero: React.FC = () => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();
  const settle = easeOut(progress(frame, 0, fps * 1.05));
  const title = easeOut(progress(frame, 18, 48));
  return (
    <Stage>
      {[0, 1, 2, 3, 4, 5].map((index) => {
        const angle = index * (Math.PI * 2) / 6 + frame * 0.0025;
        const radius = 1 - settle;
        const x = Math.cos(angle) * (620 * settle + 60 * radius);
        const y = Math.sin(angle) * (300 * settle + 30 * radius);
        const depth = 0.82 + (Math.sin(angle) + 1) * 0.055;
        return (
          <Img
            key={index}
            src={staticFile(`image/onboarding-${index + 1}.png`)}
            style={{
              position: 'absolute',
              width: 360,
              height: 298,
              objectFit: 'contain',
              left: 780 + x,
              top: 390 + y,
              transform: `translate(-50%, -50%) scale(${depth})`,
              opacity: 0.28 + settle * 0.72,
              filter: 'drop-shadow(0 16px 24px rgba(57,41,34,.25))',
            }}
          />
        );
      })}
      <Img
        src={staticFile('image/onboarding-1.png')}
        style={{
          position: 'absolute',
          width: 930,
          height: 772,
          left: 960,
          top: 535,
          objectFit: 'contain',
          transform: `translate(-50%, -50%) scale(${0.9 + settle * 0.1})`,
          filter: 'drop-shadow(0 34px 55px rgba(57,41,34,.34))',
        }}
      />
      <div
        style={{
          position: 'absolute',
          left: 76,
          top: 72,
          display: 'flex',
          alignItems: 'center',
          gap: 22,
          transform: `translateY(${(1 - title) * 22}px)`,
          opacity: title,
        }}
      >
        <Img src={staticFile('image/app-icon.png')} style={{width: 92, height: 92, borderRadius: 22, boxShadow: '0 14px 30px rgba(57,41,34,.24)'}} />
        <div>
          <div style={{fontSize: 54, lineHeight: 1, fontWeight: 850, letterSpacing: -2}}>小墨菲美食宝典</div>
          <div style={{fontSize: 22, marginTop: 12, color: '#755e50', letterSpacing: 4}}>一起发现 · 一起动手 · 一起长大</div>
        </div>
      </div>
    </Stage>
  );
};

const Carousel: React.FC = () => {
  const frame = useCurrentFrame();
  const cut = [0, 78, 139, 189, 234, 270];
  const index = cut.reduce((acc, point, i) => (frame >= point ? i : acc), 0);
  const local = frame - cut[index];
  const settle = 1 + 0.012 * Math.exp(-local / 9);
  return (
    <Stage>
      <Img
        src={staticFile(`image/onboarding-${index + 1}.png`)}
        style={{
          position: 'absolute',
          width: 1120,
          height: 930,
          objectFit: 'contain',
          left: '50%',
          top: '50%',
          transform: `translate(-50%, -50%) scale(${settle})`,
          filter: 'drop-shadow(0 28px 45px rgba(58,35,20,.28))',
        }}
      />
      <div style={{position: 'absolute', right: 84, top: 78, fontSize: 20, fontWeight: 700, color: '#806757'}}>
        0{index + 1} / 06
      </div>
    </Stage>
  );
};

const Language: React.FC = () => {
  const frame = useCurrentFrame();
  const zoomIn = easeOut(progress(frame, 25, 72));
  const zoomOut = easeOut(progress(frame, 235, 292));
  const scale = 1 + zoomIn * 0.13 - zoomOut * 0.13;
  const ring = Math.sin(Math.min(1, progress(frame, 55, 82)) * Math.PI);
  return (
    <Stage>
      <DeviceVideo src="video/language.mp4" scale={scale} />
      <div
        style={{
          position: 'absolute',
          left: 685,
          top: 300,
          width: 550,
          height: 390,
          borderRadius: 30,
          border: `6px solid rgba(183,49,76,${0.25 + ring * 0.75})`,
          boxShadow: `0 0 0 ${ring * 18}px rgba(183,49,76,${0.22 * (1 - ring)})`,
          opacity: zoomIn * (1 - zoomOut),
        }}
      />
    </Stage>
  );
};

const Photo: React.FC = () => {
  const frame = useCurrentFrame();
  const t = easeOut(progress(frame, 18, 220));
  const x = interpolate(t, [0, 0.46, 1], [760, 832, 1080]);
  const y = interpolate(t, [0, 0.46, 1], [890, 820, 500]);
  const pulse = Math.sin(progress(frame, 210, 250) * Math.PI);
  return (
    <Stage>
      <DeviceVideo src="video/photo.mp4" />
      <div style={{position: 'absolute', left: x, top: y, transform: 'translate(-50%, -50%)', opacity: progress(frame, 8, 24)}}>
        <div style={{width: 40, height: 40, borderRadius: 40, border: `5px solid ${ACCENT}`, background: 'rgba(255,255,255,.78)', boxShadow: '0 8px 18px rgba(57,41,34,.25)'}} />
        <div style={{position: 'absolute', inset: -20, borderRadius: 80, border: `4px solid rgba(183,49,76,${pulse})`, transform: `scale(${0.75 + pulse * 0.65})`}} />
      </div>
    </Stage>
  );
};

const Recognition: React.FC = () => {
  const frame = useCurrentFrame();
  const scale = interpolate(frame, [0, 150], [1, 1.06], {extrapolateRight: 'clamp'});
  return (
    <Stage>
      <DeviceVideo src="video/recognition.mp4" scale={scale} />
    </Stage>
  );
};

const Confirm: React.FC = () => {
  const frame = useCurrentFrame();
  const pop = Math.sin(progress(frame, 8, 34) * Math.PI);
  const lock = easeOut(progress(frame, 24, 58));
  return (
    <Stage>
      <DeviceVideo src="video/confirm.mp4" />
      <FocusBox x={512} y={488} w={520} h={265} alpha={lock} />
      <div
        style={{
          position: 'absolute',
          left: 1048,
          top: 442,
          width: 62,
          height: 62,
          borderRadius: 36,
          background: ACCENT,
          color: 'white',
          fontSize: 42,
          fontWeight: 900,
          display: 'grid',
          placeItems: 'center',
          transform: `scale(${0.3 + pop})`,
          opacity: pop,
          boxShadow: '0 12px 28px rgba(183,49,76,.34)',
        }}
      >
        ✓
      </div>
    </Stage>
  );
};

const Knowledge: React.FC = () => {
  const frame = useCurrentFrame();
  const draw = easeOut(progress(frame, 8, 55));
  const perimeter = 2 * (500 + 205);
  return (
    <Stage>
      <DeviceVideo src="video/knowledge.mp4" />
      <svg style={{position: 'absolute', inset: 0, width: '100%', height: '100%'}}>
        <rect
          x="520"
          y="527"
          width="500"
          height="205"
          rx="22"
          fill="none"
          stroke={ACCENT}
          strokeWidth="6"
          strokeLinecap="round"
          strokeDasharray={perimeter}
          strokeDashoffset={perimeter * (1 - draw)}
          style={{filter: 'drop-shadow(0 6px 10px rgba(183,49,76,.24))'}}
        />
      </svg>
    </Stage>
  );
};

const Recommend: React.FC = () => {
  const frame = useCurrentFrame();
  const draw = easeOut(progress(frame, 0, 180));
  const lock = easeOut(progress(frame, 180, 240));
  const endX = interpolate(draw, [0, 0.45, 1], [720, 1260, 1260]);
  const endY = interpolate(draw, [0, 0.45, 1], [714, 714, 355]);
  return (
    <Stage>
      <DeviceVideo src="video/recommend.mp4" />
      <svg style={{position: 'absolute', inset: 0, width: '100%', height: '100%'}}>
        <path
          d="M720 714 C 930 780 1210 760 1260 640 C 1300 540 1270 430 1260 355"
          fill="none"
          stroke={ACCENT}
          strokeWidth="7"
          strokeLinecap="round"
          strokeDasharray="1020"
          strokeDashoffset={1020 * (1 - draw)}
        />
        <circle cx={endX} cy={endY} r="10" fill={ACCENT} />
      </svg>
      <FocusBox x={520} y={245} w={770} h={295} alpha={lock} />
    </Stage>
  );
};

const Nutrition: React.FC = () => {
  const frame = useCurrentFrame();
  const lift = easeOut(progress(frame, 45, 115));
  const push = easeOut(progress(frame, 170, 430));
  return (
    <Stage>
      <DeviceVideo src="video/nutrition.mp4" scale={1 + push * 0.1} dim={lift * 0.16} />
      <div
        style={{
          position: 'absolute',
          left: 730,
          top: 170,
          width: 680,
          height: 290,
          borderRadius: 42,
          background: 'radial-gradient(ellipse at 50% 40%, rgba(255,245,196,.46), rgba(255,245,196,0) 68%)',
          boxShadow: `0 0 ${55 + lift * 70}px rgba(255,221,126,${0.1 + lift * 0.25})`,
          opacity: lift,
          pointerEvents: 'none',
        }}
      />
      <FocusBox x={750} y={188} w={340} h={78} alpha={lift} color={GOLD} />
      <div style={{position: 'absolute', left: 770, top: 152, fontSize: 23, fontWeight: 800, color: '#8b5d12', opacity: lift}}>番茄炒蛋 · 营养摘要</div>
    </Stage>
  );
};

const Steps: React.FC = () => {
  const frame = useCurrentFrame();
  const stops = [130, 340, 535];
  const active = stops.reduce((best, stop, i) => (Math.abs(frame - stop) < Math.abs(frame - stops[best]) ? i : best), 0);
  const pulse = Math.max(0, 1 - Math.abs(frame - stops[active]) / 32);
  const boxes = [
    {x: 500, y: 388, w: 800, h: 180},
    {x: 500, y: 500, w: 800, h: 220},
    {x: 500, y: 620, w: 800, h: 220},
  ];
  return (
    <Stage>
      <DeviceVideo src="video/steps.mp4" />
      <CornerReticle {...boxes[active]} alpha={0.25 + pulse * 0.75} />
      <div style={{position: 'absolute', left: 1350, top: 175, fontSize: 21, color: '#866f60', fontWeight: 700}}>
        孩子可以参与 · 危险步骤交给家长
      </div>
    </Stage>
  );
};

const NutritionRevisit: React.FC = () => {
  const frame = useCurrentFrame();
  const ramp = easeOut(progress(frame, 0, 42));
  const freeze = easeOut(progress(frame, 42, 62));
  const circle = easeOut(progress(frame, 62, 70));
  return (
    <Stage>
      <DeviceVideo src="video/nutrition-revisit.mp4" scale={1 + ramp * 0.08} />
      <svg style={{position: 'absolute', inset: 0, width: '100%', height: '100%', opacity: freeze}}>
        <ellipse
          cx="915"
          cy="225"
          rx="178"
          ry="54"
          fill="none"
          stroke={ACCENT}
          strokeWidth="9"
          strokeLinecap="round"
          strokeDasharray="1500"
          strokeDashoffset={1500 * (1 - circle)}
          transform="rotate(-3 915 225)"
        />
      </svg>
      <div style={{position: 'absolute', left: 760, top: 151, fontSize: 25, fontWeight: 850, color: ACCENT, opacity: circle}}>番茄炒蛋 · 满满的营养价值！</div>
    </Stage>
  );
};

const CookingVideo: React.FC = () => {
  const frame = useCurrentFrame();
  const scale = interpolate(frame, [0, 540], [1, 1.1], {extrapolateRight: 'clamp'});
  return (
    <Stage>
      <DeviceVideo src="video/cooking-video.mp4" scale={scale} />
      <div style={{position: 'absolute', left: 135, top: 115, display: 'flex', alignItems: 'center', gap: 12, fontSize: 23, fontWeight: 800, color: '#735a4d'}}>
        <span style={{width: 13, height: 13, borderRadius: 20, background: ACCENT}} />番茄炒蛋 · 烹饪视频
      </div>
    </Stage>
  );
};

const ReturnShot: React.FC = () => {
  const frame = useCurrentFrame();
  const scale = interpolate(easeOut(progress(frame, 0, 110)), [0, 1], [1.14, 1]);
  return (
    <Stage>
      <DeviceVideo src="video/return.mp4" scale={scale} />
    </Stage>
  );
};

const Outro: React.FC = () => {
  const frame = useCurrentFrame();
  const assemble = easeOut(progress(frame, 0, 88));
  const settle = easeOut(progress(frame, 88, 132));
  const cards = [
    {src: 'image/tomatoes.jpeg', x: -440, y: -260, sx: -760, sy: -420, r: -6},
    {src: 'image/onboarding-2.png', x: 440, y: -260, sx: 760, sy: -420, r: 5},
    {src: 'image/onboarding-4.png', x: -440, y: 265, sx: -760, sy: 430, r: 5},
    {src: 'image/onboarding-5.png', x: 440, y: 265, sx: 760, sy: 430, r: -5},
  ];
  const pseudo = (index: number) => ((index * 9301 + 49297) % 233280) / 233280;
  return (
    <Stage>
      <div style={{position: 'absolute', left: 960, top: 500, width: 980, height: 780, transform: 'translate(-50%, -50%)', background: `radial-gradient(circle, rgba(255,228,154,${0.2 + settle * 0.2}), transparent 68%)`}} />
      {cards.map((card, index) => (
        <Img
          key={card.src}
          src={staticFile(card.src)}
          style={{
            position: 'absolute',
            left: 960 + card.sx * (1 - assemble) + card.x * assemble,
            top: 500 + card.sy * (1 - assemble) + card.y * assemble,
            width: 390,
            height: 304,
            objectFit: 'cover',
            borderRadius: 28,
            transform: `translate(-50%, -50%) rotate(${card.r * (1 - assemble)}deg) scale(${0.76 + assemble * 0.24})`,
            boxShadow: '0 24px 50px rgba(57,41,34,.24)',
            opacity: 0.35 + assemble * 0.65,
          }}
        />
      ))}
      <div style={{position: 'absolute', left: 960, top: 520, transform: `translate(-50%, -50%) translateY(${(1 - settle) * 18}px)`, textAlign: 'center', opacity: settle}}>
        <Img src={staticFile('image/app-icon.png')} style={{width: 150, height: 150, borderRadius: 34, boxShadow: '0 25px 48px rgba(57,41,34,.3)'}} />
        <div style={{fontSize: 66, fontWeight: 900, marginTop: 18, letterSpacing: -3}}>小墨菲美食宝典</div>
        <div style={{fontSize: 24, letterSpacing: 6, color: '#765e50', marginTop: 10}}>让孩子参与每一顿家的味道</div>
      </div>
      {Array.from({length: 20}).map((_, index) => {
        const t = progress(frame, 92 + (index % 5) * 2, 148);
        const x = 960 + (pseudo(index) - 0.5) * 1200;
        const y = 920 - t * (180 + pseudo(index + 3) * 380);
        return <div key={index} style={{position: 'absolute', left: x, top: y, width: 4 + pseudo(index + 9) * 5, height: 4 + pseudo(index + 9) * 5, borderRadius: 12, background: GOLD, opacity: Math.sin(t * Math.PI) * 0.7}} />;
      })}
    </Stage>
  );
};

const School: React.FC = () => {
  const frame = useCurrentFrame();
  const enter = easeOut(progress(frame, 0, 28));
  return (
    <Stage warm={false}>
      <Img
        src={staticFile('image/school-card-base.png')}
        style={{
          position: 'absolute',
          inset: 0,
          width: '100%',
          height: '100%',
          objectFit: 'cover',
          opacity: enter,
          transform: `translateY(${(1 - enter) * 18}px) scale(${1.015 - enter * 0.015})`,
          filter: `blur(${(1 - enter) * 9}px)`,
        }}
      />
      <Img
        src={staticFile('image/school-card-credit.png')}
        style={{
          position: 'absolute',
          left: '50%',
          top: 850,
          width: 740,
          height: 110,
          transform: `translate(-50%, -50%) translateY(${(1 - enter) * 14}px)`,
          objectFit: 'contain',
          opacity: enter,
          filter: `blur(${(1 - enter) * 8}px)`,
        }}
      />
    </Stage>
  );
};

export const ShotUnit: React.FC<{shotId: ShotId; source?: string}> = ({shotId}) => {
  switch (shotId) {
    case 'hero': return <Hero />;
    case 'carousel': return <Carousel />;
    case 'language': return <Language />;
    case 'photo': return <Photo />;
    case 'recognition': return <Recognition />;
    case 'confirm': return <Confirm />;
    case 'knowledge': return <Knowledge />;
    case 'recommend': return <Recommend />;
    case 'nutrition': return <Nutrition />;
    case 'steps': return <Steps />;
    case 'nutritionRevisit': return <NutritionRevisit />;
    case 'cookingVideo': return <CookingVideo />;
    case 'return': return <ReturnShot />;
    case 'outro': return <Outro />;
    case 'school': return <School />;
  }
};
ShotUnit.displayName = 'NativeStageShot';

export const CaptionUnit: React.FC<{text: string; duration?: number}> = ({text, duration = 120}) => {
  const frame = useCurrentFrame();
  const alpha = Math.min(progress(frame, 0, 9), 1 - progress(frame, duration - 12, duration));
  return (
    <div
      style={{
        position: 'absolute',
        left: '50%',
        bottom: 34,
        transform: `translateX(-50%) translateY(${(1 - alpha) * 8}px)`,
        padding: '12px 26px 14px',
        borderRadius: 24,
        background: 'rgba(34,25,22,.78)',
        color: '#fffaf2',
        fontFamily: FONT,
        fontSize: 56,
        lineHeight: 1.25,
        fontWeight: 700,
        letterSpacing: 0.4,
        boxShadow: '0 10px 28px rgba(0,0,0,.18)',
        opacity: alpha,
        width: 'max-content',
        maxWidth: '78%',
        textAlign: 'center',
        whiteSpace: 'normal',
      }}
    >
      {text}
    </div>
  );
};
CaptionUnit.displayName = 'ChildNarrationCaption';

export const FilmVisual: React.FC<{showCaptions?: boolean}> = ({showCaptions = true}) => (
  <AbsoluteFill style={{background: '#f2e7d6'}}>
    {SHOTS.map((shot: Shot) => (
      <Sequence key={shot.id} from={shot.from} durationInFrames={shot.duration} name={shot.label}>
        <ShotUnit shotId={shot.id} source={shot.source} />
      </Sequence>
    ))}
    {showCaptions && NARRATION.map((item) => (
      <Sequence key={item.id} from={item.from} durationInFrames={item.duration} name={`字幕 ${item.id}`}>
        <CaptionUnit text={item.text} duration={item.duration} />
      </Sequence>
    ))}
  </AbsoluteFill>
);

export type MainProps = {bgm?: boolean; audio?: boolean; captions?: boolean};

export const MurphyFilm: React.FC<MainProps> = ({bgm = true, audio = true, captions = true}) => (
  <AbsoluteFill>
    <FilmVisual showCaptions={captions} />
    {audio && NARRATION.map((item) => (
      <Sequence key={`n-${item.id}`} from={item.from} durationInFrames={item.duration}>
        <Audio src={staticFile(`audio/narration-${String(item.id).padStart(2, '0')}.mp3`)} volume={1} />
      </Sequence>
    ))}
    {audio && SFX.map((item, index) => (
      <Sequence key={`sfx-${index}`} from={item.from}>
        <Audio src={staticFile(item.src)} volume={item.volume} />
      </Sequence>
    ))}
    {audio && bgm && <Audio src={staticFile('audio/bgm.mp3')} volume={0.1} loop />}
  </AbsoluteFill>
);
