"""Build the editable Jianying post-production draft for Murphy's Cookbook.

The draft contains a 60-second picture-locked plate split at all eleven shot
boundaries, four speaker-specific subtitle tracks, an editable end title, and
light synchronous effects. Character and App voices are intentionally not
embedded: they are generated from the four text tracks in Jianying so each
speaker can use a distinct voice.
"""

from __future__ import annotations

import os
import sys

import pyJianYingDraft as draft


HERE = os.path.dirname(os.path.abspath(__file__))
WORKSPACE = os.path.dirname(HERE)
SHOTCRAFT = os.path.join(WORKSPACE, "product-shotcraft")
EXPORT_MODULE = "/Users/yuzili/.agents/skills/video-shotcraft/jianying-export"
sys.path.insert(0, EXPORT_MODULE)
import mac_draft  # noqa: E402


FPS = 30
TOTAL_F = 1800
NAME = "小墨菲-60s-后期V3"
STAGING = os.path.join(HERE, "staging")
PLATE = os.path.join(HERE, "plates", "murphy-60s-picture-lock-v3.mp4")
SFX_DIR = os.path.join(SHOTCRAFT, "public", "audio")


def f2us(frame: int) -> int:
    return round(frame * 1_000_000 / FPS)


def sec_frame(seconds: float) -> int:
    return round(seconds * FPS)


SHOTS = [
    ("JMG-NAR-01", 0, 150),
    ("JMG-NAR-02", 150, 300),
    ("PROD-01-三种输入", 300, 480),
    ("PROD-02-食材确认", 480, 600),
    ("PROD-03-番茄知识", 600, 780),
    ("PROD-04-菜谱推荐", 780, 960),
    ("PROD-05-步骤安全", 960, 1140),
    ("PROD-06-双语朗读", 1140, 1320),
    ("PROD-07-菜谱视频", 1320, 1470),
    ("JMG-NAR-03", 1470, 1650),
    ("JMG-NAR-04", 1650, 1800),
]


# (speaker, text, start seconds, end seconds). Silence is deliberate at
# 16–20s and 44–49s. The English repeat is explicit so it can receive the
# father's voice independently of the App voice.
CAPTIONS = [
    ("小墨菲", "妈妈，番茄怎么还有叶子味？", 0.70, 3.90),
    ("小墨菲", "它跟鸡蛋，能变成什么？", 5.30, 6.95),
    ("父亲", "先别问我。", 7.05, 7.95),
    ("小墨菲", "那问它。", 8.10, 9.05),
    ("小墨菲", "番茄、鸡蛋……还有青菜。", 10.70, 14.90),
    ("小墨菲", "番茄也怕冷？", 20.25, 21.75),
    ("父亲", "跟谁学的？", 22.00, 23.15),
    ("小墨菲", "反正不是我。", 23.45, 25.20),
    ("小墨菲", "这个。", 26.20, 27.00),
    ("父亲", "为什么？", 27.15, 28.05),
    ("小墨菲", "篮子里都有。", 28.25, 29.80),
    ("母亲", "那先看看，谁上灶。", 30.00, 31.80),
    ("小墨菲", "热锅——", 32.25, 33.25),
    ("母亲", "这行归我。", 33.40, 34.80),
    ("小墨菲", "那洗菜归我。", 35.05, 37.10),
    ("App", "番茄炒蛋。Tomato scrambled eggs.", 38.15, 40.45),
    ("父亲", "Tomato scrambled eggs.", 40.55, 42.15),
    ("小墨菲", "你还是负责吃吧。", 42.25, 43.80),
    ("小墨菲", "等一下。先下番茄。", 49.15, 50.75),
    ("母亲", "导演，盘子呢？", 50.90, 52.45),
    ("小墨菲", "早好了。", 52.65, 54.20),
    ("父亲", "嗯……少了一样。", 55.25, 56.70),
    ("小墨菲", "少什么？", 56.85, 57.60),
    ("父亲", "第二盘。", 57.80, 58.85),
]


# Start time, relative file, volume, maximum duration in seconds.
SFX = [
    (16.15, "sfx/pop.mp3", 0.34, 0.48),
    (16.85, "sfx/pop.mp3", 0.32, 0.48),
    (17.55, "sfx/pop.mp3", 0.30, 0.48),
    (19.15, "sfx/click-camera.mp3", 0.32, 0.35),
    (44.85, "final-sfx/water-splash.mp3", 0.28, 1.20),
    (46.05, "final-sfx/paper-scissors-cut.mp3", 0.25, 2.60),
    (58.90, "final-sfx/glass-plate-slide.mp3", 0.30, 1.10),
]


SUBTITLE_STYLE = dict(
    style=draft.TextStyle(
        size=4.8,
        bold=True,
        color=(1.0, 1.0, 1.0),
        align=1,
        auto_wrapping=True,
        max_line_width=0.76,
    ),
    clip_settings=draft.ClipSettings(transform_y=-0.72),
    background=draft.TextBackground(
        color="#17130F", alpha=0.66, round_radius=0.34,
        height=0.20, width=0.20,
    ),
)


TITLE_STYLE = dict(
    style=draft.TextStyle(
        size=7.2,
        bold=True,
        color=(1.0, 0.96, 0.88),
        align=1,
        letter_spacing=3,
    ),
    clip_settings=draft.ClipSettings(transform_y=0.26),
)


def build() -> str:
    if not os.path.exists(PLATE):
        raise FileNotFoundError(f"Picture-locked plate is missing: {PLATE}")

    os.makedirs(STAGING, exist_ok=True)
    folder = draft.DraftFolder(STAGING)
    script = folder.create_draft(
        NAME, 1920, 1080, fps=FPS, allow_replace=True
    )

    script.append_track(draft.TrackSpec(draft.TrackType.video, name="画面底片"))
    for speaker in ("小墨菲", "父亲", "母亲", "App"):
        script.append_track(
            draft.TrackSpec(draft.TrackType.text, name=f"字幕-{speaker}")
        )
    script.append_track(draft.TrackSpec(draft.TrackType.text, name="品牌落版"))
    script.append_track(draft.TrackSpec(draft.TrackType.audio, name="BGM-待剪映选曲"))

    plate = draft.VideoMaterial(PLATE, material_name="60s纯画面底片")
    for _name, f0, f1 in SHOTS:
        rng = draft.Timerange(f2us(f0), f2us(f1) - f2us(f0))
        script.add_segment(
            draft.VideoSegment(plate, rng, source_timerange=rng, volume=0.0),
            "画面底片",
        )

    for speaker, text, start, end in CAPTIONS:
        rng = draft.Timerange(
            f2us(sec_frame(start)),
            f2us(sec_frame(end)) - f2us(sec_frame(start)),
        )
        script.add_segment(
            draft.TextSegment(text, rng, **SUBTITLE_STYLE),
            f"字幕-{speaker}",
        )

    title_start, title_end = sec_frame(58.95), sec_frame(60.0)
    title_rng = draft.Timerange(
        f2us(title_start), f2us(title_end) - f2us(title_start)
    )
    script.add_segment(
        draft.TextSegment("Murphy's Cookbook", title_rng, **TITLE_STYLE),
        "品牌落版",
    )

    # One or more tracks are created greedily because Jianying does not allow
    # overlapping clips on the same audio track.
    prepared = []
    for start, relative_path, volume, max_duration in SFX:
        material = draft.AudioMaterial(os.path.join(SFX_DIR, relative_path))
        start_us = f2us(sec_frame(start))
        duration_us = min(material.duration, f2us(sec_frame(max_duration)))
        prepared.append((start_us, duration_us, material, volume))

    lane_ends: list[int] = []
    placements = []
    for start_us, duration_us, material, volume in sorted(prepared):
        lane = next(
            (index for index, end_us in enumerate(lane_ends) if end_us <= start_us),
            len(lane_ends),
        )
        if lane == len(lane_ends):
            lane_ends.append(0)
            script.append_track(
                draft.TrackSpec(draft.TrackType.audio, name=f"拟音-{lane + 1}")
            )
        lane_ends[lane] = start_us + duration_us
        placements.append((lane, start_us, duration_us, material, volume))

    for lane, start_us, duration_us, material, volume in placements:
        script.add_segment(
            draft.AudioSegment(
                material,
                draft.Timerange(start_us, duration_us),
                volume=volume,
            ),
            f"拟音-{lane + 1}",
        )

    script.save()
    draft_dir = os.path.join(STAGING, NAME)
    print(f"staging draft: {draft_dir}")
    print(
        f"shots={len(SHOTS)} captions={len(CAPTIONS)} "
        f"sfx={len(SFX)} duration={TOTAL_F / FPS:.3f}s"
    )
    return draft_dir


def install(draft_dir: str) -> None:
    # Current Jianying has encrypted every existing draft, so there is no
    # readable donor fingerprint. The exporter explicitly supports this path;
    # the installed draft is opened immediately for an on-machine smoke test.
    info = mac_draft.macify(draft_dir, NAME, allow_missing_fingerprint=True)
    backup = mac_draft.install(draft_dir, NAME, info)
    print(f"installed draft: {NAME}")
    print(f"registry backup: {backup}")


if __name__ == "__main__":
    result = build()
    if "install" in sys.argv[1:]:
        install(result)
