import React from 'react';
import {Composition} from 'remotion';
import {MurphyFilm} from './Main';
import {FPS, TOTAL_FRAMES} from './timeline';

export const Root: React.FC = () => (
  <>
    <Composition id="MurphyNativeStageV2" component={MurphyFilm} defaultProps={{bgm: true, audio: true, captions: true}} durationInFrames={TOTAL_FRAMES} fps={FPS} width={1920} height={1080} />
    <Composition id="MurphyNativeStageV2NoBgm" component={MurphyFilm} defaultProps={{bgm: false, audio: true, captions: true}} durationInFrames={TOTAL_FRAMES} fps={FPS} width={1920} height={1080} />
    <Composition id="MurphyNativeStageV2Visual" component={MurphyFilm} defaultProps={{bgm: false, audio: false, captions: false}} durationInFrames={TOTAL_FRAMES} fps={FPS} width={1920} height={1080} />
  </>
);
