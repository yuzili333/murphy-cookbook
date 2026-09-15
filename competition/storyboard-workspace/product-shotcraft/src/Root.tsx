import React from 'react';
import {Composition} from 'remotion';
import {MurphyProduct39s} from './MurphyProduct39s';
import {MurphyFinal60s} from './MurphyFinal60s';

export const Root: React.FC = () => (
  <>
    <Composition
      id="MurphyProduct39s"
      component={MurphyProduct39s}
      width={1920}
      height={1080}
      fps={30}
      durationInFrames={1170}
      defaultProps={{bgm: false}}
    />
    <Composition
      id="MurphyFinal60s"
      component={MurphyFinal60s}
      width={1920}
      height={1080}
      fps={30}
      durationInFrames={1800}
    />
  </>
);
