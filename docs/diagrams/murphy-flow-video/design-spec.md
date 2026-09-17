# Murphy Cookbook iPad 流程图视频设计 spec

## 产品简报与约束

- 产品：Murphy Cookbook iPad 菜谱推荐智能体用户交互流程。依据 `../murphy-ipad-user-workflow.html` 的已交付图，不把需求文档中未实现的功能拍成现状。
- 用途：12 秒流程讲解；观众应按「对话界面 → 输入食材 → 确认食材 → 推荐菜谱 → 菜谱卡片」理解操作与因果。
- 画幅与语言：1920×1080，30 fps，简体中文。画面以图内节点、连线、标签为主，额外文案极少。
- 数据：图表是本地静态流程图，不包含个人资料、客户数据、实时数据或密钥；只采集五节点主路径。
- 页面状态：深色主题 + `signal-flow` preset。原 HTML 未启用 `meta.animation: trace`，视频层按其真实 SVG 路径制作确定性的信号接力，不宣称网页本身自动播放追踪。
- 音频：低音量 House 鼓底（Mixkit `House Vibez`，Lily J），五次真实相机快门轻触、四次短扫/短风声拟音交替、尾声一次微光音。输出带 BGM、无 BGM 两版；两版来自同一 Remotion 时间线。

| 用户要求 | 执行决定 | 取舍 |
| --- | --- | --- |
| 12 秒、五节点顺序 | 一镜连续横向巡览，360 帧 | 不插入品牌段和侧路，避免抢读图时间 |
| 逐步悬停 | 光标与相机同一路径到位，节点停留约 1 秒 | 不做五次相同的点击放大 |
| 深色 + 信号流动 | 采集 HTML 实际 preset，青绿信号沿图内四条主边生长 | 不改原始 HTML；运动由视频层负责 |
| 聚焦流程图框 | 镜头裁去页眉、结论卡等次要信息，保留主泳道和节点本体 | 最后短暂退回到五节点关系视角 |

## 视觉与动效方向

备选方向：① 扫描仪蓝图（过于冷硬）；② 霓虹数据流（装饰光效过重）；③ **温和信号导览**（选定）。选择③：图表本身是暗底细网格、青色界面节点、薄荷绿 Agent 节点、几何连线；教学用途需要清晰的因果接力，而非强冲击。

- 页面 token：背景 `#030711`，网格 `#15233a`，面板 `rgba(6,14,28,.78)`，正文 `#f5fbff`，弱正文 `#9eb0c7`，前端描边 `#67e8f9`，推荐节点描边 `#5eead4`，主箭头 `#2dd4bf`。尾段暗幕用同色网格，而非另造色板。
- 字体：页面正文与节点保持真实截图的系统/等宽层级；附加微标签用 JetBrains Mono 或系统等宽。节点正文不得被光效遮盖。
- 构图：单一水平主泳道居中；节点框约 6 px 圆角、1.5 px 细边，保留原图疏密与正交路由。节点读字段推近至 2.85 倍；尾段用暗幕仅留下主泳道，加一行产品名与五步复述作为收束，不引入独立宣传片 UI。
- 材质与光：原图深色薄面板；信号只用一条青绿短笔头、窄范围辉光与一次涟漪，避免群发 glint。
- 动效性格：能量中低、调性亲和教育；主位移 27–42f，`inOutCubic`，无弹跳/无 squash；信号沿线路匀速，节点触达后停留。

## 功能到镜头映射

已扫描 152 张镜头卡 frontmatter。首选 `cursor-flyover`（`references/shots/camera/cursor-flyover.md`，准确参考实现 `demos/camera/cursor-flyover/CursorFlyover.tsx`）：连续页面巡览，相机与光标同插值，涟漪指点。适配为一条水平轨迹和五个目标，保留光标反缩放、到位涟漪及每站静止。`draw-svg-trace` 仅作笔头/描边生长语法参考，其原卡是元素轮廓，不适合直接当流程边转场；四条信号沿现有 SVG 路径的新写 overlay，验证风险是路径与截图坐标必须精确吻合。`line-carry-transition` 是场景转场，这支视频不换场景，故不选。

Gallery：`cursor-flyover` / style-key `cursor-flyover` / `gallery/media/cursor-flyover.mp4`；`draw-svg-trace` / style-key `draw-svg-trace` / `gallery/media/draw-svg-trace.mp4`。参考样片在本地未下载，卡与 demo 参数为实现依据；不声称按样片逐像素复刻。

## 分镜与帧级时间轴（自行放行）

短片不硬套 `promo-energy-arc` 的 30–60 秒品牌/字卡/收尾结构；合并为一条导览镜头，开场主体动作给足约 3 秒，末节点留 ≥1 秒读字。

| # | 时间 | 镜头 | 关键动效 |
| --- | --- | --- | --- |
| 1 | 0.0–3.0 s / f0–89 | 实页深色信号流主泳道；聚焦「对话界面」 | 全貌柔焦归位 → 推近 → 光标到位轻触；节点停留 |
| 2 | 3.0–5.0 s / f90–149 | 横移至「输入食材」 | `chat-input` 真实折线路径青绿信号接力 → 光标悬停；读文字/语音/照片 |
| 3 | 5.0–7.0 s / f150–209 | 横移至「确认食材」 | `input-confirm` 信号过境 → 框内信息停留；突出确认先于推荐 |
| 4 | 7.0–9.0 s / f210–269 | 横移至「推荐菜谱」 | `confirm-recommend` 路径绕上缘推进，推荐节点绿边微亮 |
| 5 | 9.0–12.0 s / f270–359 | 横移至「菜谱卡片」并退到主泳道关系视角 | `recommend-recipe` 直线路径到达；节点保持约 30f，f326 起展示五节点已连通并静止 34f |

验收帧：f30/f80、f105/f140、f165/f200、f225/f260、f290/f345。低处五段说明字幕只转述图内框内容（对话入口、食材输入方式、核对与更改、确认后推荐、卡片信息），不新增产品能力。每站伴一声极轻触点；尾段一个温和微光音，不做大 slam。

音效帧表集中于 `src/Main.tsx` 的 `SFX`，入点均使用 `SHOTS.<shot>.from + offset`。四段连线生长窗口分别为 f73–96、f132–155、f192–215、f252–275；短扫音与真实短风声交替，避免四次机械复读。独立终检指出初稿音效因素材前置静音及 AAC 偏移而晚约 5–7 帧，现已按逐素材起音位置重钉，修订成片需复测。实际成片视频轨 360 帧 / 12.000 秒；音频 AAC 封装比视频轨多 0.053 秒。未进行专业听音环境下的主观审听，发行前仍需听一遍两版成片。

音频素材来源按 video-shotcraft 的 `assets/audio/ATTRIBUTION.md` 记录：`house-vibez.mp3` 是 Mixkit 的 [House Vibez / Lily J](https://assets.mixkit.co/music/745/745.mp3)；`click-camera.mp3` 是 [Camera shutter click](https://assets.mixkit.co/active_storage/sfx/1133/1133-preview.mp3)；`sweep-short.mp3` 是 [Short transition sweep](https://assets.mixkit.co/active_storage/sfx/175/175-preview.mp3)；`wind-woosh-throw.mp3` 是 [Throw hard wind woosh](https://assets.mixkit.co/active_storage/sfx/1488/1488-preview.mp3)；`sparkle-touch.mp3` 是 [Magic sparkle touch](https://assets.mixkit.co/active_storage/sfx/3083/3083-preview.mp3)。该目录记录音乐为 Mixkit Stock Music Free License、音效为 Mixkit SFX Free License；对外发布时仍按素材来源的最新条款核实。

## 制作放行

五个指定节点和四条相邻主边均在原 HTML 中存在；视觉 token 来自该 HTML 的 `signal-flow` 深色变量；镜头语法与短片时长一致。阶段 0–3 无需用户二次确认，自行放行最终素材采集。原网页与仓库既有 iOS/媒体改动保持不变。
