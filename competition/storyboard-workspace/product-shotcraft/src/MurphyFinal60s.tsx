import React from 'react';
import {AbsoluteFill, OffthreadVideo, Sequence, staticFile} from 'remotion';

const VideoBlock: React.FC<{src: string; contain?: boolean}> = ({src, contain = false}) => (
  <OffthreadVideo
    src={staticFile(src)}
    muted
    style={{width: '100%', height: '100%', objectFit: contain ? 'contain' : 'cover'}}
  />
);

/**
 * Silent picture-lock preview only. All dialogue, subtitles, music, sound
 * design, and the final brand card are intentionally deferred to Jianying.
 * Narrative clips after JMG-NAR-01 remain review placeholders until the user
 * approves each preceding segment in order.
 */
export const MurphyFinal60s: React.FC = () => (
  <AbsoluteFill style={{background: '#151216'}}>
    <Sequence from={0} durationInFrames={150}>
      <VideoBlock src="final-media/JMG-NAR-01-5s.mp4" />
    </Sequence>
    <Sequence from={150} durationInFrames={150}>
      <VideoBlock src="final-media/JMG-NAR-02-5s.mp4" />
    </Sequence>
    <Sequence from={300} durationInFrames={1170}>
      <VideoBlock src="final-media/murphy-product-39s-silent-v2.mp4" contain />
    </Sequence>
    <Sequence from={1470} durationInFrames={180}>
      <VideoBlock src="final-media/JMG-NAR-03-6s.mp4" />
    </Sequence>
    <Sequence from={1650} durationInFrames={150}>
      <VideoBlock src="final-media/JMG-NAR-04-5s.mp4" />
    </Sequence>
  </AbsoluteFill>
);

