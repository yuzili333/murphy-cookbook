"""Create the pace-trimmed, editable 剪映专业版 iPad demo project."""

from __future__ import annotations

import os
import sys
from pathlib import Path

import pyJianYingDraft as draft


ROOT = Path(__file__).resolve().parents[1]
POST = ROOT / "post"
PLATE = POST / "rhythm" / "murphy-ipad-rhythm-picture-lock.mp4"
STAGING = POST / "jianying-staging"
NAME = "小墨菲-iPad-141s-节奏优化终版"
FPS = 30
TOTAL_FRAMES = 4230
VOICE = POST / "narration"
RETIMED_VOICE = POST / "narration-timed"
BGM = POST / "rhythm" / "music-jianying-bed.m4a"


def f2us(frame: int) -> int:
    return round(frame * 1_000_000 / FPS)


def sec2f(seconds: float) -> int:
    return round(seconds * FPS)


SHOTS = [
    ("01-开屏", 0, 300),
    ("02-双语", 300, 600),
    ("03-番茄照片", 600, 900),
    ("04-真实识别", 900, 1020),
    ("05-确认番茄", 1020, 1230),
    ("06-番茄百科", 1230, 1530),
    ("07-菜谱推荐", 1530, 1890),
    ("08-营养Hero", 1890, 2460),
    ("09-安全步骤Hero", 2460, 3180),
    ("10-营养回看Hero", 3180, 3480),
    ("11-烹饪视频", 3480, 4020),
    ("12-回菜谱", 4020, 4140),
    ("13-嘉祥落版", 4140, 4230),
]


# Sentence 04 spans the real tomato selection and recognition, ending before
# the result appears. Sentence 06 begins when the actual knowledge window opens.
CAPTIONS = [
    ("社区菜市场，我来啦！好多好多菜啊，又可以买买买啦", 0.3),
    ("正在打开菜谱智能体，双语模式，中英文启动切换！", 10.5),
    ("选择一个食材，识别试试看。", 22.2),
    ("开启多模态模型的识别功能。它正在处理中", 28.1),
    ("结果来了，好可爱的番茄。加入食材清单", 34.1),
    ("看看它的食材小百科。这么丰富的营养啊！", 44.2),
    ("看看午餐可以用番茄做什么好吃的呢？", 51.5),
    ("wow，菜谱卡片出来啦，配料、用量统统都有，这些营养摘要我要记下来可以给小伙伴炫耀一番", 63.4),
    ("我可以帮助妈妈洗番茄，切菜和热锅会用到刀和火，交给妈妈来操作。", 89.2),
    ("怪不得妈妈提醒我要多吃蔬菜，全是满满的营养价值！", 106.6),
    ("快看这里还有烹饪视频，等我长大一点要自己动手学会这道菜。", 116.5),
    ("学会做菜啦！", 136.1),
]


SUBTITLE_PARTS = {
    4: [("开启多模态模型的识别功能。", 28.1, 31.2), ("它正在处理中", 31.2, 32.6)],
    8: [("wow，菜谱卡片出来啦，配料、用量统统都有，", 63.4, 69.7),
        ("这些营养摘要我要记下来", 69.7, 74.1),
        ("可以给小伙伴炫耀一番", 74.1, 76.9)],
    9: [("我可以帮助妈妈洗番茄，", 89.2, 93.2),
        ("切菜和热锅会用到刀和火，交给妈妈来操作。", 93.2, 98.7)],
}


CAPTION_STYLE = dict(
    style=draft.TextStyle(
        size=3.5,
        bold=True,
        color=(1.0, 1.0, 1.0),
        align=1,
        auto_wrapping=True,
        max_line_width=0.75,
    ),
    clip_settings=draft.ClipSettings(transform_y=-0.75),
    background=draft.TextBackground(
        color="#241C25", alpha=0.66, round_radius=0.30,
        height=0.16, width=0.18,
    ),
)


def build() -> Path:
    if not PLATE.is_file():
        raise FileNotFoundError(PLATE)
    STAGING.mkdir(parents=True, exist_ok=True)
    folder = draft.DraftFolder(str(STAGING))
    script = folder.create_draft(NAME, 1920, 1080, fps=FPS, allow_replace=True)
    script.append_track(draft.TrackSpec(draft.TrackType.video, name="产品画面-13镜"))
    script.append_track(draft.TrackSpec(draft.TrackType.text, name="儿童旁白字幕-锁定原文"))
    script.append_track(draft.TrackSpec(draft.TrackType.audio, name="儿童旁白-剪映朗读"))
    script.append_track(draft.TrackSpec(draft.TrackType.audio, name="温暖背景音乐"))
    script.append_track(draft.TrackSpec(draft.TrackType.audio, name="真实点击拟音"))

    material = draft.VideoMaterial(str(PLATE), material_name="141秒真实iPad节奏优化底片")
    for name, start, end in SHOTS:
        rng = draft.Timerange(f2us(start), f2us(end) - f2us(start))
        script.add_segment(
            draft.VideoSegment(material, rng, source_timerange=rng, volume=0.0),
            "产品画面-13镜",
        )
    for i, (line, start) in enumerate(CAPTIONS, 1):
        audio = (VOICE / "04-rhythm.mp3" if i == 4 else
                 (RETIMED_VOICE if i in (1, 6) else VOICE) / f"{i:02}.mp3")
        if not audio.is_file():
            raise FileNotFoundError(audio)
        mat = draft.AudioMaterial(str(audio), material_name=f"儿童旁白{i:02}")
        first = sec2f(start)
        end = first + round(mat.duration * FPS / 1_000_000)
        if f2us(first) + mat.duration > f2us(4140):
            raise RuntimeError(f"Narration {i:02} crosses the school endcard")
        rng = draft.Timerange(f2us(first), mat.duration)
        script.add_segment(draft.AudioSegment(mat, rng, volume=1.0),
                           "儿童旁白-剪映朗读")
        if i in SUBTITLE_PARTS:
            parts = SUBTITLE_PARTS[i]
            if "".join(part[0] for part in parts) != line:
                raise RuntimeError(f"Subtitle parts for sentence {i:02} changed the approved words")
            for phrase, part_start, part_end in parts:
                part_rng = draft.Timerange(f2us(sec2f(part_start)),
                                            f2us(sec2f(part_end))-f2us(sec2f(part_start)))
                script.add_segment(draft.TextSegment(phrase, part_rng, **CAPTION_STYLE),
                                   "儿童旁白字幕-锁定原文")
        else:
            # The market line ends exactly as the third carousel page begins;
            # do not let a subtitle tail spill onto the recognition story.
            subtitle_end = 180 if i == 1 else min(4140, end + 6)
            subtitle_rng = draft.Timerange(f2us(first), f2us(subtitle_end) - f2us(first))
            script.add_segment(draft.TextSegment(line, subtitle_rng, **CAPTION_STYLE),
                               "儿童旁白字幕-锁定原文")
    if not BGM.is_file():
        raise FileNotFoundError(BGM)
    music = draft.AudioMaterial(str(BGM), material_name="剪映曲库-美好的时光-轻柔钢琴")
    script.add_segment(draft.AudioSegment(
        music, draft.Timerange(0, min(music.duration, f2us(TOTAL_FRAMES))),
        volume=1.0), "温暖背景音乐")
    script.save()
    result = STAGING / NAME
    print(f"Draft: {result}")
    print(f"Shots: {len(SHOTS)}, subtitles: {len(CAPTIONS)}, frames: {TOTAL_FRAMES}")
    return result


def install(result: Path) -> None:
    export_module = "/Users/yuzili/.agents/skills/video-shotcraft/jianying-export"
    sys.path.insert(0, export_module)
    import mac_draft  # noqa: E402

    info = mac_draft.macify(str(result), NAME, allow_missing_fingerprint=True)
    backup = mac_draft.install(str(result), NAME, info)
    print(f"Installed: {NAME}; registry backup: {backup}")


if __name__ == "__main__":
    result = build()
    if "install" in sys.argv[1:]:
        install(result)
