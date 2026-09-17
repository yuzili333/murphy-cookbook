# video-shotcraft 共同创作设计记录（方向 A 最终确认）

本文件记录最初确认的 183 秒方向 A。最新 141 秒成片保留方向 A 的画面语法，按用户后续要求缩短静止段并更新第 04 句；最终时长与镜头以 `SHOTCRAFT-FINAL-STORYBOARD.md` 为准。

## 已确认的产品简报

| 项目 | 决定 | 依据 |
|---|---|---|
| 用途与观众 | 比赛评审观看；让评委看清小学生介绍的真实产品功能 | 用户于 2026-09-16 确认 |
| 产品与功能 | 小墨菲 iPad 菜谱智能体；开屏、双语切换、番茄照片识别、确认、食材知识、推荐、营养摘要、安全烹饪步骤、匹配视频 | `project.json`、`NARRATION-SCREENPLAY.md`、`apps/ios/MurphyCookbook` |
| 时长与画幅 | 产品段 180 秒、学校落版 3 秒，合计 183 秒；1920×1080、30 fps、16:9 | 已确认的 13 镜 Storyboard Workspace |
| 声音 | 用户锁定的 12 句中文儿童旁白；学校落版无新增旁白 | `NARRATION-SCREENPLAY.md` |
| 画面来源 | 前 180 秒仅用真实横屏 iPad Simulator App；结尾使用温江嘉祥外国语学校校区官方标识 | `DESIGN.md`、用户确认 |
| 数据口径 | 使用用户提供的 `media/tomatoes.jpeg`；不露私密对话或环境值。结尾使用用户提供的 `media/logo-jiaxiang.png`，理念和创作者署名按用户指定 | `RECORDING-CHECKLIST.md`、本轮素材 |

## 已确认的需求到执行决策

| 需求 | 项目证据 | 执行决定 |
|---|---|---|
| 评委能核实功能 | 原 App 有真实照片、确认卡、推荐和播放器入口 | 操作过程可读；每镜只用一种主引导动效，重要文字停稳 |
| 旁白与画面同步 | 12 句原文已锁定 | 按实际 UI 出现时点配音；第 08 镜长句先以自然儿童语速试录，不靠加速填时长 |
| 第 06 镜提到营养 | 确认卡内嵌百科只显示 `kidFact`、`safetyNote`；完整知识 sheet 有 `nutritionValues` | 用户同意用同一真实会话、推荐后录得的完整番茄知识页作显式剪辑插镜；不伪装成确认卡点击直接打开 |
| 菜谱真实连续 | 菜谱用量、营养摘要、步骤和视频均依实际返回内容显示 | 第 08–11 镜使用同一真实菜谱；用量非空，步骤支持孩子洗番茄与妈妈用刀、热锅，视频与菜名匹配 |
| 产品画面完整 | 既有分镜要求完整模拟器比例 | 整块设备画面可做轻推和薄框引导；不拆屏幕、重画 UI 或叠第二设备框 |
| 学校结尾 | 用户已提供温江校区完整长标识 `media/logo-jiaxiang.png` | 03:00–03:03 独立落版，保持原图比例；不生成近似校徽 |

## App 视觉 token 预检

- 背景 `#FFF8EA`，卡片表面 `#FFFEF8`，柔和表面 `#F8EEE7`，边线 `#EAD7B9`；来自 `App/Theme.swift`。
- 品牌主色约 `#733F70`（`BrandPink.colorset` 的 sRGB 数值换算）；莓果强调 `#B84E5F`，香草绿 `#3F7566`；来自资源色及 `App/Theme.swift`。
- 菜名用 SwiftUI serif 粗体；开屏标题用圆体粗字；正文、说明、用量和安全提示用系统字。后期中文字幕沿用 `DESIGN.md` 的 PingFang SC，不给真实 UI 换字。
- App 卡片半径约 22 pt、紧凑卡片约 16 pt，软边线和浅阴影；横屏主要内容最大宽度约 1160 pt、左右留白约 32 pt。
- 本轮仅从源码提取少量 token；没有采集页面截图、用户数据、原始录屏或最终素材。

## 文字视觉方向（A 已选定）

### A｜暖白绘本聚焦（推荐）

视觉主张：让评委像翻看一本会动的烹饪绘本，目光始终落在真正的 App 内容上。

- 关键词：温暖、亲近、清楚、轻快、留白。
- 字体/色彩/材质：保留真实 App UI；后期字幕用 PingFang SC，暖白 `#FFF8EA` 与表面 `#FFFEF8` 作延伸，莓果红 `#B84E5F` 只作单点薄框，香草绿 `#3F7566` 用于知识和安全内容；材质沿用 App 的柔和卡片与浅阴影。
- 镜头运动：整体设备轻推约 1%–3%，焦点框缓入后停稳，轮播和步骤由真实操作带动；一次动作落定后给阅读时间。
- 适合原因与取舍：贴合儿童讲述、绘本式 App 和 `37°C教育` 收尾；运动克制，评委能核对原生画面。取舍是瞬间冲击较弱，英雄镜头要靠停留和声音做重点。

### B｜清晰功能导览

视觉主张：以比赛评审的阅读路线为核心，一次只指向一个可核实的功能证据。

- 关键词：明确、有序、干净、可信、节制。
- 字体/色彩/材质：真实 App UI 原样保留；字幕用 PingFang SC 与系统字层级，品牌主色 `#733F70` 作章节微提示，香草绿 `#3F7566` 作知识/安全焦点，暖白和原生卡片边线维持温度。
- 镜头运动：设备多数时候静置，齿轮、确认条目、营养摘要和步骤用短薄框引导；界面状态之间以干净剪接和轻淡化衔接。
- 适合原因与取舍：功能点清楚，长句与复杂步骤更易读。取舍是诗意和童趣少一些，需靠儿童声线、开屏画和学校尾版提供情绪。

用户于 2026-09-16 确认方向 A 为最终视觉方向。B 保留在此仅作备选记录，不进入后续制作。

## 方向 A 静态 styleframe

- 源文件：`styleframes/direction-a.html`；Playwright 渲染脚本：`styleframes/render-styleframes.mjs`。
- 1920×1080 预览：`styleframes/01-market.png`、`styleframes/02-language.png`、`styleframes/03-photo-entry.png`、`styleframes/04-recipe-nutrition.png`、`styleframes/05-school-endcard.png`。前三张检查开屏、语言选项和照片入口；第四张是实拍模拟器番茄炒蛋卡营养 hero；第五张使用用户提供的温江嘉祥校区长标识。
- 临时画面只在 CSS 排版中包一层深色设备轮廓以预览 16:9 构图；正式产品画面将使用完整 Simulator 设备录屏，不另画或叠加第二设备框。字幕带、薄框与奶油白外围属于方向确认用后期层。
- 营养样张来自同一次真实操作：系统相册选取 `tomatoes.jpeg` → 模型识别确认卡仅显示番茄 → 点击推荐 → 返回真实 `番茄炒蛋` 卡。AX 菜谱 ID 是 `recipe-recipe_gen_summary_番茄炒蛋_1`，不是 UI 测试夹具。卡片显示番茄 1 个、鸡蛋 2 个、15 分钟、6–12 岁及完整“富含蛋白质和维生素，低脂清淡”摘要；截图源为 `styleframes/captures/recipe-nutrition-upright.png`。此静态帧不等于已录制第 08 镜视频。
- 原生横屏卡片原先省略营养摘要末尾；`RecipeMessageViews.swift` 让摘要在至多三行内自然换行。照片菜单内系统选择器原先未打开；`AgentComposerView.swift` 改为由菜单按钮呈现选择器。两处修复已经在模拟器实际验证，仍需完成录屏及最终旁白审核。
- 已人工检查五张视觉样张：营养框落在真实摘要，学校标识完整保留原比例，片尾签名在 logo 下方清楚可读；全部 16:9。

状态：方向 A 与功能到镜头运动映射已由用户确认；用户素材、真实营养卡样张、13 镜模拟器源片与剪映成片均已完成。`SHOTCRAFT-FINAL-STORYBOARD.md` 已同步为实际 183 秒终版镜头表，成片由剪映专业版完成后期与本地导出。

## Gallery 卡片与样片溯源

下表是已读取准确卡片和 demo TSX 的**备选**动作来源。正式分镜首选原生 UI 与自定义薄框；Gallery 样片仅在索引中核对了地址，尚未播放动态样片，因此不能据此声称做过逐帧样片对照。

| 功能备选 | 卡片 / 变体 | 准确 demo TSX | Gallery 样片相对地址 |
|---|---|---|---|
| 02、05 点击后聚焦 | `input-trigger-moves / cursor-performance` | `demos/interaction/input-trigger-moves/CursorPerformancePunchIn.tsx` | `./media/cursor-performance.mp4?v=1784437314610` |
| 04 真实等待轻推 | `tension-camera-moves / slow-push-in` | `demos/camera/tension-camera-moves/SlowPushIn.tsx` | `./media/slow-push-in.mp4?v=1784437314801` |
| 06、10→11 可见接缝 | `shot-transitions / shot-transitions-5` | `demos/transition/shot-transitions/FocusHandoffTransition.tsx` | `./media/shot-transitions-5.mp4?v=1784437314737` |
| 08 营养备选轻划 | `marker-underline-title / marker-underline-title` | `demos/typography/marker-underline-title/MarkerUnderlineTitle.tsx` | `./media/marker-underline-title.mp4?v=1784437314635` |
