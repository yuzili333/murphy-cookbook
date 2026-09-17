"""Sync Storyboard Workspace metadata to the verified pace-trimmed cut."""

from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT.parent.parent
TIMELINE = json.loads((Path(__file__).parent / "timeline.json").read_text())
PROJECT = ROOT / "project.json"


def tc(frame: int) -> str:
    seconds = frame // 30
    return f"{seconds // 60:02d}:{seconds % 60:02d}"


project = json.loads(PROJECT.read_text())
project["title"] = "小墨菲 iPad 核心功能演示｜2:21 节奏优化版"
project["scriptDraft"] = project["scriptDraft"].replace("前 180 秒", "前 138 秒")
project["scriptDraft"] = project["scriptDraft"].replace("03:00–03:03", "02:18–02:21")
production = project["production"]
production.update({
    "status": "complete-verified",
    "durationSeconds": 141,
    "capturePolicy": "The first 138 seconds use only real landscape iPad Simulator App operations and the real App video player. The final 3-second school card uses the authentic supplied school logo and typeset text.",
    "pictureLock": "post/rhythm/murphy-ipad-rhythm-picture-lock.mp4",
    "timeline": "post/rhythm/timeline.json",
    "actualRecognition": "The true image recognition returns within seconds. The fourth shot remains 4 s; the new child narration ends before the real result appears. The photo picker was recut from the verified CFR recording to eliminate a VFR seek jump.",
    "postStatus": "The pace-trimmed Jianying Professional project contains 13 editable product/school shots, 12 child-voice lines, staged subtitles and a softly resolving piano bed. Its 141-second MOV is a native local Jianying export, with a stream-copy MP4. Frame review verified the corrected photo→work→result order, nutrition, adult safety, real video playback and official school end card.",
    "jianyingDraft": "post/jianying-staging/小墨菲-iPad-141s-节奏优化终版",
    "finalMovie": "exports/小墨菲-iPad-141s-节奏优化终版.mp4",
    "previousMovie": "exports/小墨菲-iPad-183s-比赛终版.mp4",
})

for shot, timing in zip(project["shots"], TIMELINE, strict=True):
    first, last = timing["inFrame"], timing["outFrame"]
    shot["duration"] = timing["durationSeconds"]
    shot["mediaUrl"] = f"post/rhythm/shots/{timing['shot']}.mp4"
    prefix = f"{tc(first)}–{tc(last)}"
    shot["visualPrompt"] = re.sub(r"^\d{2}:\d{2}–\d{2}:\d{2}", prefix,
                                   shot["visualPrompt"])
    shot["notes"] = shot["notes"].replace("post/timeline.json", "post/rhythm/timeline.json")
    shot["notes"] = shot["notes"].replace("183秒", "141秒")
    shot["notes"] = shot["notes"].replace("03:00", "02:18")
    if timing["shot"] == "03-photo" and "节奏优化时从该次真实相册录屏" not in shot["notes"]:
        shot["notes"] += " 节奏优化时从该次真实相册录屏的已校验 CFR 片段剪去中间停顿，确认卡不会提前出现。"
    if timing["shot"] == "04-recognition":
        shot["dialogue"] = "学生旁白：开启多模态模型的识别功能。它正在处理中"
        if "新版萌娃旁白" not in shot["notes"]:
            shot["notes"] += " 新版萌娃旁白 00:28.1–00:32.4；‘正在处理中’在照片已发出、结果尚未返回时结束。"
    if timing["shot"] == "13-school-endcard":
        for old, new in (("03:01.2", "02:19.2"), ("03:01.8", "02:19.8"),
                         ("03:03", "02:21"), ("03:00", "02:18")):
            shot["visualPrompt"] = shot["visualPrompt"].replace(old, new)
            shot["notes"] = shot["notes"].replace(old, new)

PROJECT.write_text(json.dumps(project, ensure_ascii=False, indent=2) + "\n")
INDEX = DATA / "projects.json"
index = json.loads(INDEX.read_text())
for item in index["projects"]:
    if item["id"] == project["id"]:
        item["title"] = project["title"]
        item["updatedAt"] = "2026-09-16T00:00:00.000Z"
INDEX.write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n")
print(f"Workspace: {project['title']}, {sum(s['duration'] for s in project['shots'])} seconds")
