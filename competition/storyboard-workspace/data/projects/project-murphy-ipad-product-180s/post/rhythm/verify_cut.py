"""Validate the current Storyboard Workspace and exported media."""

from __future__ import annotations

import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT.parent.parent
project = json.loads((ROOT / "project.json").read_text())
index = json.loads((DATA / "projects.json").read_text())
timeline = json.loads((Path(__file__).parent / "timeline.json").read_text())
assert any(item["id"] == project["id"] and item["title"] == project["title"]
           for item in index["projects"])
assert len(project["shots"]) == len(timeline) == 13
assert sum(shot["duration"] for shot in project["shots"]) == 141
assert sum(shot["duration"] for shot in project["shots"][:12]) == 138
assert project["shots"][3]["dialogue"].endswith("开启多模态模型的识别功能。它正在处理中")
assert timeline[-1]["inFrame"] == 4140 and timeline[-1]["outFrame"] == 4230
assert all(a["outFrame"] == b["inFrame"] for a, b in zip(timeline, timeline[1:]))

for shot, timing in zip(project["shots"], timeline, strict=True):
    assert shot["duration"] * 30 == timing["outFrame"] - timing["inFrame"]
    assert (ROOT / shot["mediaUrl"]).is_file(), shot["mediaUrl"]


def frames(path: Path) -> int:
    return int(subprocess.check_output([
        "ffprobe", "-v", "error", "-select_streams", "v:0", "-count_frames",
        "-show_entries", "stream=nb_read_frames", "-of", "csv=p=0", str(path),
    ], text=True).strip())


for rel in (project["production"]["pictureLock"], project["production"]["finalMovie"],
            "exports/小墨菲-iPad-141s-节奏优化终版.mov"):
    path = ROOT / rel
    assert path.is_file() and frames(path) == 4230, rel

assert frames(ROOT / "post/rhythm/shots/05-confirm.mp4") == 210
assert frames(ROOT / "post/rhythm/shots/11-cooking-video.mp4") == 540
assert (ROOT / "exports/小墨菲-iPad-183s-比赛终版.mp4").is_file()
print("PASS: Workspace index, 13 contiguous shots, 141 s, revised line, 4230-frame picture lock and native export")
