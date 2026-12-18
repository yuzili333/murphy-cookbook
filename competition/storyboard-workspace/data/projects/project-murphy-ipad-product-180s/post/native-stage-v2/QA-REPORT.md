# Native Stage V2 QA

## 结论

- 15 镜连续覆盖 4530 帧，合计 151.00 秒；无时间线缺口。
- 比赛评审版为 H.264/AAC、1920×1080、30fps、151.00 秒。
- 剪映应用内终版已逐帧裁到 `02:31:00`；直出 MOV 的视频流为 4530 帧 / 151.000 秒，交付 MP4 的视频与音频均为 151.000 秒。
- 剪映交付 MP4 为 H.264/AAC、1920×1080、30fps、4530 帧，Integrated Loudness `-14.6 LUFS`、True Peak `-1.0 dBTP`。
- 无背景音乐版为 H.264/AAC、1920×1080、30fps、151.00 秒，共 4530 帧。
- 视觉母版为 Apple ProRes 422 Standard、10-bit `yuv422p10le`、1920×1080、30fps、151.00 秒，无音轨。
- 第一帧完整显示真实 iPad 机身、圆角、前置摄像头区域和侧键；Simulator 顶部工具栏未进入画面。
- 片中没有 `iPadOS Native · SwiftUI` 技术标识，没有黑帧。
- 最终学校帧完整显示官方温江校区 Logo、`37°C教育`、理念句和 `2.1班 余一芯`。

## Workbench parity

命令：

```bash
npm run parity -- --frames 60,600,1125,2325,3480,3900,4490
```

结果：退出码 0。七个抽检帧均为 `0/2073600` 差异像素，最大通道差 0。

## 画面审查

- 逐镜静帧：`remotion/out/qa/shot-01.png` 至 `shot-15.png`。
- 总览：`remotion/out/qa/native-stage-contact.png`。
- 最终成片总览：`out/qa/final-contact.png`。
- 第一帧：`out/qa/final-first-frame.png`。
- 番茄炒蛋营养 Hero：`out/qa/final-nutrition.png`。
- 番茄炒蛋营养回看：`out/qa/final-nutrition-revisit.png`。
- 烹饪视频起始与中段：`out/qa/final-cooking-start.png`、`out/qa/final-cooking-mid.png`。
- 学校结尾帧：`out/qa/final-school.png`。
- `blackdetect=d=0.2:pix_th=0.02` 无任何黑帧事件。

`freezedetect` 检出的长停位全部落在计划中的读取或交互停顿：语言控件、相册选择、番茄确认、小百科、菜谱结果、营养摘要和分段步骤。模型等待镜头另有 1.00→1.06 的持续推镜；烹饪视频 02:01–02:19 使用同次成功会话中 98.0–108.1 秒的连续播放片段做匀速延展，播放器裁区未检出超过 0.5 秒的冻结。旧片 00:47–00:55 的无意义等待未沿用。

两段营养强调均使用同一次真实生成结果中的“番茄炒蛋”卡片：68–87 秒为聚光与金色焦点框，111–121 秒为加速回看和手绘圈注。叙事字幕有效字号为 56px；长句自动换为两行，未超出 1080p 安全区。

## 音频

- 比赛评审版测得 Integrated Loudness `-14.7 LUFS`，True Peak `-1.2 dBTP`，符合“约 -14 LUFS、峰值不高于 -1 dBTP”的目标。
- 无背景音乐版测得 Integrated Loudness `-14.7 LUFS`，True Peak `-1.2 dBTP`。
- 12 句旁白使用锁定音频；第 04 句源文件为 `post/narration/04-rhythm.mp3`，内容是“开启多模态模型的识别功能。它正在处理中”。
- 无背景音乐版保留儿童旁白与 Shotcraft 拟音。
- 剪映原始直出测得 `-20.1 LUFS` / `-3.0 dBTP`；交付 MP4 对该直出的同一音轨做两遍响度母带处理，画面流未重编码。

## 真实性

- `01-onboarding-device-final.mov`：真实六页启动轮播。
- `02-language-device.mov`：真实中文→English→中文切换。
- `03-recognition-recommend-device.mov`：照片、真实多模态识别、番茄确认、菜谱、步骤和同名番茄炒蛋视频来自同一次成功会话。
- 成片未使用旧的无设备边框录屏。

## 工程验证

- `npx tsc --noEmit`：通过。
- `npx remotion compositions src/index.ts`：三项合成均为 4530 帧、1920×1080、30fps。
- `project.json`：15 镜帧位连续，合计 4530 帧；JSON 语法通过。
- `workbench.json`：JSON 语法通过。
- 剪映 `draft_content.json`：JSON 语法通过；V2 草稿已安装到本机剪映草稿库并复制回项目交付目录。
- 剪映专业版应用内检查：15 段画面、12 段儿童旁白、12 段原生字幕、BGM 与 7 个拟音均可见；开场、真实识别等待和学校落版抽查通过；片尾拟音尾部已从 `02:31:01` 裁到 `02:31:00`。
- 剪映交付 MP4：`ffprobe` 确认视频/音频均为 151.000 秒、视频 4530 帧；`blackdetect=d=0.2:pix_th=0.02` 未报告黑帧事件。

本次未运行 `pnpm harness:verify`：没有修改 Web、Server、SwiftUI 或 API 行为；验证范围仅为 Storyboard、Remotion、Workbench、媒体和剪映草稿。
