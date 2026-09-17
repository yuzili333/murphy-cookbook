import React from 'react';
import { Composition, registerRoot } from 'remotion';
import { MurphyFlowVideo } from './Main';

const Root: React.FC = () => (
  <Composition
    id="MurphyFlowVideo"
    component={MurphyFlowVideo}
    durationInFrames={360}
    fps={30}
    width={1920}
    height={1080}
    defaultProps={{ bgm: true }}
  />
);

registerRoot(Root);
