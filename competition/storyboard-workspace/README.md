# 《小墨菲：从菜市场到亲子厨房》Storyboard Workspace

这是为嘉祥 AI 创意大赛准备的 60 秒电影级演示视频分镜工程。工程遵循 Codex Storyboard `0.5.4` 的本地数据结构，可直接作为 `CODEX_STORYBOARD_DATA_DIR` 使用。

同一 `data` 工作台另有独立的 [2:21 iPad 核心功能演示项目](data/projects/project-murphy-ipad-product-180s/README.md)：16:9、13 镜；前 138 秒来自真实横屏 iPad Simulator App，结尾 3 秒为温江嘉祥学校落版。节奏优化成片及剪映可编辑草稿已完成，原 60 秒项目及素材保持独立。

## 项目参数

- 项目 ID：`project-murphy-competition-60s`
- 画幅：16:9 横屏
- 时长：60 秒
- 镜头数：10
- 叙事路线：菜市场求知 → AI 感知与确认 → 产品闭环 → 亲子成果
- 产品载体：原生 iPadOS App（SwiftUI）
- 视觉路线：温暖手绘电影感家庭叙事 + 真实 iPad App 录屏 + 克制的产品动效

## 目录

```text
storyboard-workspace/
├── README.md
├── PRODUCTION.md
├── references/
└── data/
    ├── projects.json
    └── projects/project-murphy-competition-60s/
        ├── project.json
        ├── DESIGN.md
        ├── media/
        └── generation/
```

## 打开方式

当前会话已经启动工作台，可直接打开：

`http://127.0.0.1:43218/project/project-murphy-competition-60s`

以后如需独立重新启动，先取得官方 Codex Storyboard 源码，然后在本仓库根目录运行：

```bash
git clone https://github.com/Yuuhann1999/codex-storyboard.git /path/to/codex-storyboard
node /path/to/codex-storyboard/server.mjs \
  --data-dir "$PWD/competition/storyboard-workspace/data" \
  --port 43218
```

然后访问 `http://127.0.0.1:43218/project/project-murphy-competition-60s`。

如果使用 Codex 插件模式，请在启动 Codex 前把 `CODEX_STORYBOARD_DATA_DIR` 指向本目录下的 `data`，重启或新开会话后再使用 `@codex-storyboard` 打开分镜台。

## 生产原则

1. 所有 iPad UI 必须来自真实 App 录屏或高分辨率截图，不用文生图伪造可读界面。
2. 先制作镜头 02–08 的产品演示，再生成镜头 01、09、10 的叙事素材，以真实 UI 为视觉锚点。
3. 先做 10 秒风格样片（镜头 01–02），确认角色、厨房、iPad 外观和调色后再批量生成。
4. 角色对白与 App 朗读按镜头分轨录制，保留片头呼吸、界面点击声、人物停顿和尾帧空间；不使用贯穿全片的功能解说旁白。
5. 明火、热油、刀具和蒸煮画面只允许由家长操作；孩子只参与清洗、确认、搅拌冷食材和装盘等安全动作。
