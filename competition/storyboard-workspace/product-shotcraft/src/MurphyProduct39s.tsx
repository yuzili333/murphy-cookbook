import React from 'react';
import {AbsoluteFill, OffthreadVideo, Sequence, staticFile} from 'remotion';

export type MurphyProductProps = {bgm: boolean};

const SHOTS = [
  {id: 'PROD-01', from: 0, duration: 180, src: 'captures/device-recordings/prod-01-device.mp4'},
  {id: 'PROD-02', from: 180, duration: 120, src: 'captures/device-recordings/prod-02-device.mp4'},
  {id: 'PROD-03', from: 300, duration: 180, src: 'captures/device-recordings/prod-03-device.mp4'},
  {id: 'PROD-04', from: 480, duration: 180, src: 'captures/device-recordings/prod-04-device.mp4'},
  {id: 'PROD-05', from: 660, duration: 180, src: 'captures/device-recordings/prod-05-device.mp4'},
  {id: 'PROD-06', from: 840, duration: 180, src: 'captures/device-recordings/prod-06-device.mp4'},
  {id: 'PROD-07', from: 1020, duration: 150, src: 'captures/device-recordings/prod-07-device.mp4'},
] as const;

/**
 * Product picture lock made only from complete Simulator recordings.
 * The recording already contains the real iPad bezel, so no synthetic device
 * shell, PageCam crop, screenshot replacement, caption, voice, BGM, or SFX is
 * composited around it. Voiceover and sound design are intentionally deferred
 * to the Jianying edit.
 */
const SimulatorRecording: React.FC<{src: string}> = ({src}) => (
  <AbsoluteFill style={{backgroundColor: '#151216', alignItems: 'center', justifyContent: 'center'}}>
    <OffthreadVideo
      src={staticFile(src)}
      muted
      style={{
        width: '100%',
        height: '100%',
        objectFit: 'contain',
        objectPosition: 'center',
      }}
    />
  </AbsoluteFill>
);

export const MurphyProduct39s: React.FC<MurphyProductProps> = () => (
  <AbsoluteFill style={{backgroundColor: '#151216'}}>
    {SHOTS.map((shot) => (
      <Sequence key={shot.id} from={shot.from} durationInFrames={shot.duration}>
        <SimulatorRecording src={shot.src} />
      </Sequence>
    ))}
  </AbsoluteFill>
);

