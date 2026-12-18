import fs from 'node:fs';
import path from 'node:path';

const here = path.dirname(new URL(import.meta.url).pathname);
const projectDir = path.resolve(here, '../..');
const projectPath = path.join(projectDir, 'project.json');
const snapshotPath = path.join(projectDir, 'project-141s.snapshot.json');
const indexPath = path.resolve(projectDir, '../../projects.json');

const existing = JSON.parse(fs.readFileSync(projectPath, 'utf8'));
if (!fs.existsSync(snapshotPath)) fs.copyFileSync(projectPath, snapshotPath);

const sec = (value) => Math.round(value * 30);
const rows = [
  ['001', '品牌与产品 Hero', 0, 5, 'orbit-ring-title-open', '', '第一帧完整 iPad，六页真实轮播画面环绕 App 品牌。'],
  ['002', '六页启动轮播', 5, 10, 'beat-cut-accelerando', 'video/onboarding.mp4', '六页真实开屏按故事顺序逐渐加速。'],
  ['003', '中英文切换', 15, 10, 'segmented-thumb-hero', 'video/language.mp4', '真实设置页中文→English→中文，最终停留中文。'],
  ['004', '选择番茄照片', 25, 10, 'cursor-flyover-touch', 'video/photo.mp4', '真实 PhotosPicker，只选择番茄。'],
  ['005', '多模态识别等待', 35, 5, 'slow-push-in', 'video/recognition.mp4', '真实照片消息与停止按钮；无假进度。'],
  ['006', '番茄确认卡', 40, 6, 'pop-burst-confirm', 'video/confirm.mp4', '真实番茄结果和推荐按钮。'],
  ['007', '番茄小百科', 46, 10, 'draw-svg-trace', 'video/knowledge.mp4', '真实知识内容与安全提醒。'],
  ['008', '生成菜谱', 56, 12, 'line-carry-transition', 'video/recommend.mp4', '真实推荐过渡与菜谱列表。'],
  ['009', '菜谱与营养摘要 Hero', 68, 19, 'spotlight-hero-card', 'video/nutrition.mp4', '真实番茄炒蛋卡、配料、用量和营养摘要。'],
  ['010', '烹饪步骤与安全分工', 87, 24, 'brake-reticle-lock', 'video/steps.mp4', '孩子洗番茄；刀、热锅和明火交给家长。'],
  ['011', '营养摘要回看', 111, 10, 'freeze-annotate', 'video/nutrition-revisit.mp4', '同一菜谱的同一营养摘要。'],
  ['012', 'App 内烹饪视频', 121, 18, 'slow-push-in', 'video/cooking-video.mp4', '同名番茄炒蛋视频保持真实播放。'],
  ['013', '返回番茄炒蛋菜谱', 139, 4, 'pull-back-isolation', 'video/return.mp4', '拉回完整设备并结束旁白。'],
  ['014', '产品发布会式收尾', 143, 5, 'outro-group-photo-launch', '', '四张功能画面围绕 App 品牌形成全家福。'],
  ['015', '温江嘉祥学校落版', 148, 3, 'blur-slide', '', '官方校区 Logo、37°C教育和 2.1班 余一芯。'],
];

const dialogue = [
  '社区菜市场，我来啦！好多好多菜啊，又可以买买买啦',
  '',
  '正在打开菜谱智能体，双语模式，中英文启动切换！',
  '选择一个食材，识别试试看。',
  '开启多模态模型的识别功能。它正在处理中',
  '结果来了，好可爱的番茄。加入食材清单',
  '看看它的食材小百科。这么丰富的营养啊！',
  '看看午餐可以用番茄做什么好吃的呢？',
  'wow，菜谱卡片出来啦，配料、用量统统都有，这些营养摘要我要记下来可以给小伙伴炫耀一番',
  '我可以帮助妈妈洗番茄，切菜和热锅会用到刀和火，交给妈妈来操作。',
  '怪不得妈妈提醒我要多吃蔬菜，全是满满的营养价值！',
  '快看这里还有烹饪视频，等我长大一点要自己动手学会这道菜。',
  '学会做菜啦！',
  '',
  '',
];

existing.title = '小墨菲 iPad 电影级宣传片｜Shotcraft Native Stage V2';
existing.scriptDraft = '小学二年级创作者以自然儿童声线介绍小墨菲美食宝典。真实横屏 iPad 设备从第一帧出现，依次完成六页开屏、双语切换、番茄照片识别、确认与百科、番茄炒蛋菜谱、营养摘要、亲子安全步骤、同名烹饪视频、产品收尾和温江嘉祥学校落版。';
if (!existing.previousProduction) existing.previousProduction = existing.production;
existing.production = {
  status: 'complete-verified',
  version: 'Shotcraft Native Stage V2',
  durationSeconds: 151,
  totalFrames: 4530,
  fps: 30,
  resolution: '1920x1080',
  captureDevice: 'iPad Pro 13-inch (M5) Simulator, iPadOS 26.5, landscape, Show Device Bezels enabled',
  capturePolicy: 'The complete real hardware frame is visible from frame one. Only the Simulator toolbar is cropped. Screen and bezel move as one pixel layer.',
  continuityPolicy: 'Photo upload, multimodal recognition, tomato confirmation, recipe generation, steps and matching video are from one successful real session.',
  remotionProject: 'post/native-stage-v2/remotion',
  workbenchManifest: 'post/native-stage-v2/remotion/src/workbench.ts',
  workbenchJson: 'post/native-stage-v2/workbench.json',
  jianyingDraft: 'post/jianying-staging/小墨菲_iPad_NativeStage_v2',
  jianyingFinalMovie: 'post/native-stage-v2/exports/小墨菲-iPad-NativeStage-v2-剪映终版.mp4',
  jianyingDirectExport: 'post/native-stage-v2/exports/小墨菲-iPad-NativeStage-v2-剪映终版.mov',
  finalMovie: 'post/native-stage-v2/exports/小墨菲-iPad-NativeStage-v2-比赛评审版.mp4',
  noBgmMovie: 'post/native-stage-v2/exports/小墨菲-iPad-NativeStage-v2-无背景音乐.mp4',
  visualMaster: 'post/native-stage-v2/exports/小墨菲-iPad-NativeStage-v2-ProRes422-视觉母版.mov',
  previousMovie: 'exports/小墨菲-iPad-141s-节奏优化终版.mp4',
  qaReport: 'post/native-stage-v2/QA-REPORT.md',
  parity: 'exit 0; 7/7 sampled frames pixel-identical',
  loudness: '-14.7 LUFS integrated; -1.2 dBTP true peak',
  jianyingLoudness: '-14.6 LUFS integrated; -1.0 dBTP true peak',
};
existing.shots = rows.map(([id, title, start, duration, effect, source, notes], index) => ({
  id: `native-stage-v2-${id}`,
  rollType: index < 13 ? 'A-ROLL' : 'B-ROLL',
  mediaType: 'video',
  duration,
  dialogue: dialogue[index] ? `学生旁白：${dialogue[index]}` : '',
  visualPrompt: `${String(Math.floor(start / 60)).padStart(2, '0')}:${String(start % 60).padStart(2, '0')}–${String(Math.floor((start + duration) / 60)).padStart(2, '0')}:${String((start + duration) % 60).padStart(2, '0')}。${title}；主效果 ${effect}。${notes}`,
  generator: index < 13 ? 'simulator-recording+remotion' : 'remotion-composite',
  mediaUrl: source ? `post/native-stage-v2/remotion/public/${source}` : '',
  effect,
  startFrame: sec(start),
  endFrame: sec(start + duration),
  notes,
  generationStatus: 'ready',
}));
fs.writeFileSync(projectPath, JSON.stringify(existing, null, 2) + '\n');

const index = JSON.parse(fs.readFileSync(indexPath, 'utf8'));
const item = index.projects.find((project) => project.id === existing.id);
if (item) {
  item.title = existing.title;
  item.updatedAt = '2026-09-29T00:00:00.000Z';
}
fs.writeFileSync(indexPath, JSON.stringify(index, null, 2) + '\n');
console.log(`Updated ${projectPath}`);
console.log(`Updated ${indexPath}`);
