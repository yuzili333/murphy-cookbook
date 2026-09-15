import React from 'react';
import {OffthreadVideo, staticFile} from 'remotion';

/** Exact ClipCard idea from the Shotcraft library, adapted to a 16:9 real clip. */
export const ClipCard: React.FC<{
  src: string;
  width: number;
  height: number;
  playbackRate?: number;
  startFrom?: number;
  radius?: number;
}> = ({src, width, height, playbackRate = 1, startFrom = 0, radius = 24}) => (
  <div style={{width, height, borderRadius: radius, overflow: 'hidden', background: '#111', boxShadow: '0 24px 70px rgba(37,18,30,.28)'}}>
    <OffthreadVideo
      src={staticFile(src)}
      startFrom={startFrom}
      playbackRate={playbackRate}
      muted
      style={{width, height, objectFit: 'cover', display: 'block'}}
    />
  </div>
);
