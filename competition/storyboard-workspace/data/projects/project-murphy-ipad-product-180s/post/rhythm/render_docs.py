"""Render the current narration and shot tables from Workspace data."""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
project = json.loads((ROOT / "project.json").read_text())
timeline = json.loads((Path(__file__).parent / "timeline.json").read_text())


def tc(frame: int) -> str:
    sec = frame // 30
    return f"{sec // 60:02d}:{sec % 60:02d}"


visuals = [
    "六页真实开屏轮播，先菜市场，再识别与亲子厨房故事",
    "空白对话页打开真实设置，英文切回中文",
    "系统相册仅选一张番茄照片；中段相册停顿已剪短",
    "同次真实照片上传、识别工作态与结果返回",
    "番茄确认卡和真实‘推荐菜谱’按钮",
    "确认卡内嵌百科，明确剪辑插入后续打开的真实营养知识页",
    "点击推荐，保留真实生成过渡与返回菜谱列表",
    "同一‘番茄炒蛋’卡的配料、用量和营养摘要 Hero 框",
    "同一卡真实做法与孩子洗番茄、家长用刀用火步骤 Hero 框",
    "回看同一菜谱营养摘要 Hero 框",
    "App 内同名烹饪视频持续播放",
    "返回同一菜谱卡并稳定停留",
    "官方温江校区 logo、37°C 教育理念和渐入署名",
]
checks = [
    "市场旁白只落在前两张市场画面；后四页留音乐。",
    "语言选项来自真实设置；结束停在中文。",
    "只用番茄；不输入文字，不演示麦克风识别。",
    "新句约 00:28.1–00:32.4；‘它正在处理中’在结果约 00:33.0 出现前收完。",
    "‘结果来了’在真实番茄结果出现后；确认卡只剩番茄。",
    "营养一句在真实营养栏目可读时发声；两次入口是明确插镜。",
    "午餐问句对应推荐按钮与真实生成状态；不伪造等待进度。",
    "长句约 13 秒，hero 框圈原生摘要；其后仍留数秒阅读。",
    "洗番茄在孩子步骤；刀、热锅在家长步骤；留下逐行阅读时间。",
    "旁白与同一真实营养摘要对应。",
    "全镜保持实际播放；菜名、视频与卡片一致。",
    "末句在学校卡出现前结束。",
    "无旁白；署名约 02:19.2–02:19.8 渐入，末帧完整可读。",
]

rows_narration = []
rows_shots = []
for number, (shot, timing, visual, check) in enumerate(zip(project["shots"], timeline, visuals, checks, strict=True), 1):
    first, last = timing["inFrame"], timing["outFrame"]
    interval = f"{tc(first)}–{tc(last)}"
    line = shot["dialogue"].removeprefix("学生旁白：")
    rows_narration.append(f"| {number:02} | {interval} | {visual} | {f'“{line}”' if line else '无新增旁白'} | {check} |")
    rows_shots.append(f"| {number:02} | {interval} `[{first},{last})` | {visual} | {check} |")

narration = "\n".join([
    "# 2:21 儿童旁白与画面定位稿", "",
    "当前 12 句使用剪映‘萌娃’儿童声线。第 04 句按用户最新要求更新，其余句沿用原文；配音、字幕与真实功能画面逐镜对应。实际入点及拆字幕时间见 `post/build_jianying_draft_rhythm.py`。", "",
    "| 镜头 | 时间 | 画面落点 | 儿童旁白原文 | 对位检查 |",
    "|---|---|---|---|---|", *rows_narration, "",
    "识别阶段的照片选择和模型工作状态都来自同一次真实录屏，旁白句尾在结果帧之前结束。营养和烹饪步骤是供评审阅读的稳定镜头，视频段持续播放。产品末句在 02:18 前结束，学校卡只留轻钢琴尾音。", "",
])
(ROOT / "NARRATION-SCREENPLAY.md").write_text(narration)

storyboard = "\n".join([
    "# 小墨菲 iPad 核心功能演示｜方向 A 节奏优化成片分镜", "",
    "当前成片 16:9、1920×1080、30 fps，产品画面 138 秒 / 4140 帧，学校落版 3 秒 / 90 帧，合计 141 秒 / 4230 帧。每段左闭右开；实际来源与入出点见 `post/rhythm/timeline.json`，旧 183 秒首版仍在 `exports/` 留存。", "",
    "画面保留完整真实 iPad Simulator 比例；可读 App UI 只来自录屏。营养与安全步骤的 Hero 框仅引导视线，剪映儿童旁白和轻钢琴已完成本地混音。", "",
    "| # | 成片时间 / 帧 | 真正入片的画面 | 配音与验收锚点 |",
    "|---|---|---|---|", *rows_shots, "",
    "**节奏调整：**用已校验的相册录屏定帧率版本跳过相册停顿，避免可变帧率裁切使识别结果提前闪现；确认卡静止段从首版约 15 秒缩为约 6 秒。真实照片上传、工作态、确认、推荐、步骤与视频的顺序未被重排。", "",
    "模型接口不稳的早期尝试片未入片。最终‘番茄炒蛋’卡、家长承担刀火的步骤和同名已审核视频来自成功采集的真实 App 画面；知识页作为同一持久会话后续操作的明确插镜，不伪装为一次连续弹窗。", "",
])
(ROOT / "SHOTCRAFT-FINAL-STORYBOARD.md").write_text(storyboard)
qa_rows = []
for number, (timing, visual, check) in enumerate(zip(timeline, visuals, checks, strict=True), 1):
    interval = f"{tc(timing['inFrame'])}–{tc(timing['outFrame'])}"
    qa_rows.append(f"| {number:02} / {interval} | {visual} | {check} | 已核对 |")
qa = "\n".join([
    "# 2:21 成片画面—旁白核对表", "",
    "剪映终版已本地导出，逐镜复核通过。实际源区间见 `post/rhythm/timeline.json`，终版为 `exports/小墨菲-iPad-141s-节奏优化终版.mp4`。", "",
    "| 镜头 / 成片时间 | 真实画面证据 | 声画对应与验收点 | 结果 |",
    "|---|---|---|---|", *qa_rows, "",
    "产品段 138 秒，学校落版 3 秒，总计 141 秒 / 4230 视频帧。食材确认卡约六秒，照片选择、真实工作态和结果出现顺序已按帧复核；长留白仅用于营养摘要和亲子烹饪步骤阅读。知识页是后续同一会话的明确剪辑插镜。", "",
])
(ROOT / "QA-MATRIX.md").write_text(qa)
print("Rendered current narration, storyboard and QA tables")
