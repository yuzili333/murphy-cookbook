# Native Stage V2 production

本目录保留 Shotcraft Native Stage V2 的正式设备录屏、Remotion 工程、Workbench 清单、逐镜 QA 和最终导出。旧 141 秒成片及原剪映工程仍在项目原位置，未覆盖。

## 目录

- `capture/device/`：保留真实 iPad 外框的 60fps Simulator 窗口录屏。
- `remotion/public/video/`：只裁除 Simulator 工具栏后的分镜素材；设备框未拆层。
- `remotion/src/`：15 镜、字幕、旁白、SFX 和 Workbench 同源时间表。
- `remotion/out/qa/`：15 张逐镜静帧与总览联系表。
- `workbench.json`：可审阅的多轨工程描述。
- `exports/`：比赛评审版、无背景音乐版、ProRes 422 视觉母版、剪映应用内直出 MOV、剪映响度母版 MP4 和 `CHECKSUMS.sha256`。

剪映应用内完成的最终可编辑工程为 `小墨菲_iPad_NativeStage_v2`。片尾拟音已在剪映内逐帧裁到 `02:31:00`；`小墨菲-iPad-NativeStage-v2-剪映终版.mov` 保留剪映原始直出，`小墨菲-iPad-NativeStage-v2-剪映终版.mp4` 是交付用的 151.000 秒响度母版。

## 重现

```bash
cd remotion
npm install
npx tsc --noEmit
npx remotion compositions src/index.ts
zsh scripts/render-qa-stills.sh
```

工作台以 Video Shotcraft 当前仓库打开：

```bash
node workbench/scripts/open.mjs /absolute/path/to/post/native-stage-v2/remotion
cd workbench
npm run parity -- --frames 60,600,1125,2325,3480,3900,4490
```
