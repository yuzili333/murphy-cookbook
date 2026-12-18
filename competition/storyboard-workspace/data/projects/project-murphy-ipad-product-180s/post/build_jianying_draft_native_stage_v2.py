"""Build the editable Jianying Professional project for Shotcraft Native Stage V2."""

from __future__ import annotations

import sys
from pathlib import Path

import pyJianYingDraft as draft


ROOT = Path(__file__).resolve().parents[1]
POST = ROOT / "post"
V2 = POST / "native-stage-v2"
PLATE = V2 / "exports" / "小墨菲-iPad-NativeStage-v2-ProRes422-视觉母版.mov"
STAGING = POST / "jianying-staging"
NAME = "小墨菲_iPad_NativeStage_v2"
FPS = 30
TOTAL_FRAMES = 4530
VOICE = POST / "narration"
BGM = V2 / "remotion" / "public" / "audio" / "bgm.mp3"
AUDIO = V2 / "remotion" / "public" / "audio"


def f2us(frame: int) -> int:
    return round(frame * 1_000_000 / FPS)


SHOTS = [
    ("01-品牌Hero", 0, 150),
    ("02-六页轮播", 150, 450),
    ("03-双语切换", 450, 750),
    ("04-选择番茄", 750, 1050),
    ("05-真实识别", 1050, 1200),
    ("06-确认番茄", 1200, 1380),
    ("07-番茄百科", 1380, 1680),
    ("08-菜谱生成", 1680, 2040),
    ("09-营养Hero", 2040, 2610),
    ("10-安全步骤", 2610, 3330),
    ("11-营养回看", 3330, 3630),
    ("12-烹饪视频", 3630, 4170),
    ("13-返回菜谱", 4170, 4290),
    ("14-产品收尾", 4290, 4440),
    ("15-学校落版", 4440, 4530),
]

CAPTIONS = [
    (1, "社区菜市场，我来啦！好多好多菜啊，又可以买买买啦", 21),
    (2, "正在打开菜谱智能体，双语模式，中英文启动切换！", 465),
    (3, "选择一个食材，识别试试看。", 774),
    (4, "开启多模态模型的识别功能。它正在处理中", 1059),
    (5, "结果来了，好可爱的番茄。加入食材清单", 1203),
    (6, "看看它的食材小百科。这么丰富的营养啊！", 1404),
    (7, "看看午餐可以用番茄做什么好吃的呢？", 1704),
    (8, "wow，菜谱卡片出来啦，配料、用量统统都有，这些营养摘要我要记下来可以给小伙伴炫耀一番", 2064),
    (9, "我可以帮助妈妈洗番茄，切菜和热锅会用到刀和火，交给妈妈来操作。", 2640),
    (10, "怪不得妈妈提醒我要多吃蔬菜，全是满满的营养价值！", 3360),
    (11, "快看这里还有烹饪视频，等我长大一点要自己动手学会这道菜。", 3660),
    (12, "学会做菜啦！", 4200),
]

CAPTION_STYLE = dict(
    style=draft.TextStyle(
        size=6.0,
        bold=True,
        color=(1.0, 1.0, 1.0),
        align=1,
        auto_wrapping=True,
        max_line_width=0.75,
    ),
    clip_settings=draft.ClipSettings(transform_y=-0.75),
    background=draft.TextBackground(
        color="#241C25", alpha=0.72, round_radius=0.30,
        height=0.16, width=0.18,
    ),
)

SFX = [
    ("sfx-shimmer.mp3", 6, 0.22),
    ("sfx-select.mp3", 501, 0.20),
    ("sfx-select.mp3", 660, 0.16),
    ("sfx-confirm.mp3", 1209, 0.18),
    ("sfx-marker.mp3", 1395, 0.12),
    ("sfx-transition.mp3", 1683, 0.16),
    ("sfx-shimmer.mp3", 4440, 0.14),
]


def build() -> Path:
    if not PLATE.is_file():
        raise FileNotFoundError(PLATE)
    STAGING.mkdir(parents=True, exist_ok=True)
    folder = draft.DraftFolder(str(STAGING))
    script = folder.create_draft(NAME, 1920, 1080, fps=FPS, allow_replace=True)
    script.append_track(draft.TrackSpec(draft.TrackType.video, name="Shotcraft视觉母版-15镜"))
    script.append_track(draft.TrackSpec(draft.TrackType.text, name="儿童旁白字幕-锁定原文"))
    script.append_track(draft.TrackSpec(draft.TrackType.audio, name="儿童旁白-12句"))
    script.append_track(draft.TrackSpec(draft.TrackType.audio, name="温暖背景音乐"))
    script.append_track(draft.TrackSpec(draft.TrackType.audio, name="Shotcraft拟音"))

    material = draft.VideoMaterial(str(PLATE), material_name="Native Stage V2 ProRes 422视觉母版")
    for name, start, end in SHOTS:
        timerange = draft.Timerange(f2us(start), f2us(end) - f2us(start))
        script.add_segment(
            draft.VideoSegment(material, timerange, source_timerange=timerange, volume=0.0),
            "Shotcraft视觉母版-15镜",
        )

    for index, text, start in CAPTIONS:
        voice_path = VOICE / ("04-rhythm.mp3" if index == 4 else f"{index:02}.mp3")
        voice = draft.AudioMaterial(str(voice_path), material_name=f"儿童旁白{index:02}")
        audio_range = draft.Timerange(f2us(start), voice.duration)
        script.add_segment(draft.AudioSegment(voice, audio_range, volume=1.0), "儿童旁白-12句")
        caption_end = min(TOTAL_FRAMES, start + round(voice.duration * FPS / 1_000_000) + 8)
        caption_range = draft.Timerange(f2us(start), f2us(caption_end) - f2us(start))
        script.add_segment(draft.TextSegment(text, caption_range, **CAPTION_STYLE), "儿童旁白字幕-锁定原文")

    music = draft.AudioMaterial(str(BGM), material_name="温暖钢琴背景音乐")
    script.add_segment(
        draft.AudioSegment(music, draft.Timerange(0, f2us(TOTAL_FRAMES)), volume=0.22),
        "温暖背景音乐",
    )

    for filename, start, volume in SFX:
        sfx = draft.AudioMaterial(str(AUDIO / filename), material_name=filename)
        remaining = f2us(TOTAL_FRAMES) - f2us(start)
        duration = min(sfx.duration, remaining)
        script.add_segment(
            draft.AudioSegment(sfx, draft.Timerange(f2us(start), duration), volume=volume),
            "Shotcraft拟音",
        )

    script.save()
    result = STAGING / NAME
    print(f"Draft: {result}")
    print(f"Shots: {len(SHOTS)}, captions: {len(CAPTIONS)}, frames: {TOTAL_FRAMES}")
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
