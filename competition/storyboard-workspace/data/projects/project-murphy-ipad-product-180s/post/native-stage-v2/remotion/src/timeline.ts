export const FPS = 30;
export const TOTAL_FRAMES = 151 * FPS;

export type ShotId =
  | 'hero'
  | 'carousel'
  | 'language'
  | 'photo'
  | 'recognition'
  | 'confirm'
  | 'knowledge'
  | 'recommend'
  | 'nutrition'
  | 'steps'
  | 'nutritionRevisit'
  | 'cookingVideo'
  | 'return'
  | 'outro'
  | 'school';

export type Shot = {
  id: ShotId;
  label: string;
  from: number;
  duration: number;
  source?: string;
  effect: string;
};

const sec = (value: number) => Math.round(value * FPS);

export const SHOTS: Shot[] = [
  {id: 'hero', label: 'S01 品牌与产品 Hero', from: sec(0), duration: sec(5), effect: 'orbit-ring-title-open'},
  {id: 'carousel', label: 'S02 六页启动轮播', from: sec(5), duration: sec(10), source: 'video/onboarding.mp4', effect: 'beat-cut-accelerando'},
  {id: 'language', label: 'S03 中英文切换', from: sec(15), duration: sec(10), source: 'video/language.mp4', effect: 'segmented-thumb-hero'},
  {id: 'photo', label: 'S04 选择番茄照片', from: sec(25), duration: sec(10), source: 'video/photo.mp4', effect: 'cursor-flyover-touch'},
  {id: 'recognition', label: 'S05 多模态识别等待', from: sec(35), duration: sec(5), source: 'video/recognition.mp4', effect: 'slow-push-in'},
  {id: 'confirm', label: 'S06 番茄确认卡', from: sec(40), duration: sec(6), source: 'video/confirm.mp4', effect: 'pop-burst-confirm'},
  {id: 'knowledge', label: 'S07 番茄小百科', from: sec(46), duration: sec(10), source: 'video/knowledge.mp4', effect: 'draw-svg-trace'},
  {id: 'recommend', label: 'S08 生成菜谱', from: sec(56), duration: sec(12), source: 'video/recommend.mp4', effect: 'line-carry-transition'},
  {id: 'nutrition', label: 'S09 菜谱与营养摘要 Hero', from: sec(68), duration: sec(19), source: 'video/nutrition.mp4', effect: 'spotlight-hero-card'},
  {id: 'steps', label: 'S10 烹饪步骤与安全分工', from: sec(87), duration: sec(24), source: 'video/steps.mp4', effect: 'brake-reticle-lock'},
  {id: 'nutritionRevisit', label: 'S11 营养摘要回看', from: sec(111), duration: sec(10), source: 'video/nutrition-revisit.mp4', effect: 'freeze-annotate'},
  {id: 'cookingVideo', label: 'S12 App 内烹饪视频', from: sec(121), duration: sec(18), source: 'video/cooking-video.mp4', effect: 'slow-push-in'},
  {id: 'return', label: 'S13 返回番茄炒蛋菜谱', from: sec(139), duration: sec(4), source: 'video/return.mp4', effect: 'pull-back-isolation'},
  {id: 'outro', label: 'S14 产品发布会式收尾', from: sec(143), duration: sec(5), effect: 'outro-group-photo-launch'},
  {id: 'school', label: 'S15 学校落版', from: sec(148), duration: sec(3), effect: 'blur-slide'},
];

export const NARRATION = [
  {id: 1, from: sec(0.7), duration: sec(8), text: '社区菜市场，我来啦！好多好多菜啊，又可以买买买啦'},
  {id: 2, from: sec(15.5), duration: sec(7.3), text: '正在打开菜谱智能体，双语模式，中英文启动切换！'},
  {id: 3, from: sec(25.8), duration: sec(4), text: '选择一个食材，识别试试看。'},
  {id: 4, from: sec(35.3), duration: sec(4.4), text: '开启多模态模型的识别功能。它正在处理中'},
  {id: 5, from: sec(40.1), duration: sec(5.9), text: '结果来了，好可爱的番茄。加入食材清单'},
  {id: 6, from: sec(46.8), duration: sec(5.4), text: '看看它的食材小百科。这么丰富的营养啊！'},
  {id: 7, from: sec(56.8), duration: sec(5.2), text: '看看午餐可以用番茄做什么好吃的呢？'},
  {id: 8, from: sec(68.8), duration: sec(13.4), text: 'wow，菜谱卡片出来啦，配料、用量统统都有，这些营养摘要我要记下来可以给小伙伴炫耀一番'},
  {id: 9, from: sec(88), duration: sec(9.3), text: '我可以帮助妈妈洗番茄，切菜和热锅会用到刀和火，交给妈妈来操作。'},
  {id: 10, from: sec(112), duration: sec(7), text: '怪不得妈妈提醒我要多吃蔬菜，全是满满的营养价值！'},
  {id: 11, from: sec(122), duration: sec(8.1), text: '快看这里还有烹饪视频，等我长大一点要自己动手学会这道菜。'},
  {id: 12, from: sec(140), duration: sec(1.8), text: '学会做菜啦！'},
];

export const SFX = [
  {from: sec(0.2), src: 'audio/sfx-shimmer.mp3', volume: 0.25},
  {from: sec(16.7), src: 'audio/sfx-select.mp3', volume: 0.22},
  {from: sec(22), src: 'audio/sfx-select.mp3', volume: 0.18},
  {from: sec(40.3), src: 'audio/sfx-confirm.mp3', volume: 0.2},
  {from: sec(46.5), src: 'audio/sfx-marker.mp3', volume: 0.14},
  {from: sec(56.1), src: 'audio/sfx-transition.mp3', volume: 0.18},
  {from: sec(148), src: 'audio/sfx-shimmer.mp3', volume: 0.16},
];
