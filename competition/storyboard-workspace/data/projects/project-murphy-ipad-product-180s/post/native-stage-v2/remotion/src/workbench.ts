import React, {type FC} from 'react';
import {CaptionUnit, FilmVisual, ShotUnit} from './Main';
import {FPS, NARRATION, SFX, SHOTS, TOTAL_FRAMES, type ShotId} from './timeline';

type UnitProps = {shotId?: ShotId; source?: string};
const ShotAdapter: FC<UnitProps> = ({shotId = 'hero', source}) => React.createElement(ShotUnit, {shotId, source});
ShotAdapter.displayName = 'NativeStageShot';

type CaptionProps = {text?: string; duration?: number};
const CaptionAdapter: FC<CaptionProps> = ({text = '', duration = 120}) => React.createElement(CaptionUnit, {text, duration});
CaptionAdapter.displayName = 'ChildNarrationCaption';

export const WORKBENCH = {
  name: '小墨菲 iPad · Shotcraft Native Stage V2',
  revision: 'native-stage-v2-2026-09-29',
  fps: FPS,
  width: 1920,
  height: 1080,
  total: TOTAL_FRAMES,
  background: '#f2e7d6',
  shots: SHOTS.map((shot) => ({
    id: shot.id,
    label: `${shot.label} · ${shot.effect}`,
    from: shot.from,
    duration: shot.duration,
    component: ShotAdapter as FC<Record<string, unknown>>,
    props: {shotId: shot.id, source: shot.source ?? ''},
    cardId: `native-${shot.id}`,
    cardName: shot.effect,
    schema: [
      {type: 'text', key: 'source', label: '真实录屏素材', default: shot.source ?? ''},
    ],
  })),
  captions: NARRATION.map((item) => ({
    id: `caption-${item.id}`,
    label: `儿童旁白字幕 ${item.id}`,
    from: item.from,
    duration: item.duration,
    component: CaptionAdapter as FC<Record<string, unknown>>,
    props: {text: item.text, duration: item.duration},
    durationProp: 'duration',
    cardId: 'child-caption',
    cardName: '儿童旁白字幕',
    schema: [{type: 'textarea', key: 'text', label: '字幕', default: item.text}],
  })),
  sfx: SFX.map((item) => ({from: item.from, duration: 90, src: item.src, volume: item.volume})),
  bgm: [{from: 0, duration: TOTAL_FRAMES, src: 'audio/bgm.mp3', volume: 0.1}],
  order: ['captions', 'overlays', 'transitions'] as const,
  original: FilmVisual as FC<Record<string, unknown>>,
};
