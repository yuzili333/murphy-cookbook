# Narrative Storyboard — 从菜市场到亲子厨房

本工程只负责 60 秒演示片中的“叙事”画面，不替代镜头 03–08 的真实 iPad App 录屏。

## 叙事映射

| 场景 | 主片时间码 | 主片镜头 | Keyframe |
|---|---:|---|---|
| 菜市场发现与求知 | 00:00–00:10 | shot-001 / shot-002 | 3 帧 |
| 安全亲子烹饪 | 00:49–00:55 | shot-009 | 2 帧 |
| 家庭成果收束 | 00:55–01:00 | shot-010 | 1 帧 |

## 最终 Keyframe

| 镜头 | 画面功能 | 文件 |
|---|---|---|
| scene_01_shot_001 | 菜市场与亲子关系建立 | `keyframes/scene_01_shot_001.png` |
| scene_01_shot_002 | 食材观察与求知欲点燃 | `keyframes/scene_01_shot_002.png` |
| scene_01_shot_003 | 横屏 iPad 主动探索 | `keyframes/scene_01_shot_003.png` |
| scene_02_shot_001 | 安全分工与家庭协作 | `keyframes/scene_02_shot_001.png` |
| scene_02_shot_002 | 家长处理高温步骤 | `keyframes/scene_02_shot_002.png` |
| scene_03_shot_001 | 番茄炒蛋成果与家庭收束 | `keyframes/scene_03_shot_001.png` |

全部画面使用内置 ImageGen 生成；`scene_02_shot_001` 额外进行一次局部修复，移除了模型误生成的第二台平板，保留其余构图与角色不变。

## 导演原则

- 情绪线：惊喜发现 → 专注求知 → 安全协作 → 自豪分享。
- 视觉锚点：番茄、藤编菜篮、横屏 iPad、番茄炒蛋。
- 产品真实：所有可读 UI 在后期使用真实 iPad 录屏合成；生成画面不绘制界面文字。
- 儿童安全：刀具、热锅、明火和热油只由父母操作；小墨菲仅观察、清洗、递盘和摆盘。
- 输出：16:9 横屏 Keyframe，作为 HyperFrames/视频生成的首帧或导演参考。

## 文件结构

```text
narrative-storyboard/
├── bible/
├── scenes/
├── shots/
├── prompts/
├── keyframes/
└── reviews/
```
