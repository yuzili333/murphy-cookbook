"""Assemble the pace-trimmed picture lock from genuine iPad recordings.

The 4:3 Simulator framebuffer is rotated upright, kept whole, and framed on a
warm 16:9 canvas. Only the separate three-second school card is graphic work.
"""

from __future__ import annotations

import json
import subprocess
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "media"
POST = ROOT / "post"
PIECES = POST / "rhythm" / "pieces"
SHOTS = POST / "rhythm" / "shots"
PLATE = POST / "rhythm" / "murphy-ipad-rhythm-picture-lock.mp4"
FPS = 30

RAW = {
    "opening": MEDIA / "shot-001-onboarding.mp4",
    "language": MEDIA / "shot-002-language.mp4",
    "main": MEDIA / "attempt-03-fresh-tomato.mp4",
    "knowledge": MEDIA / "shot-006-knowledge-safe-retake.mp4",
    "card": MEDIA / "shot-008-012-nutrition-knowledge-return.mp4",
    "video": MEDIA / "shot-011-video-take-02.mp4",
    # The original 16 s photo shot is already CFR and was visually verified.
    # Recut that same genuine operation to avoid VFR seek skipping ahead to
    # the recognition result before the PhotosPicker closes.
    "photoCFR": POST / "shots" / "03-photo.mp4",
}

# Preserve authentic action/response transitions; shorten inert holds.
# Every interval remains a real source interval from a reviewed recording.
PLAN = [
    ("01-onboarding", 10, [("opening", 0, 5), ("opening", 8.5, 9.5),
                            ("opening", 16.5, 17.5), ("opening", 17.5, 18.5),
                            ("opening", 18.5, 19.5), ("opening", 19.5, 20.5)]),
    ("02-language", 10, [("language", 15, 18), ("language", 44, 46),
                         ("language", 74, 78), ("language", 97.8, 97.9)]),
    ("03-photo", 10, [("photoCFR", 4, 12), ("photoCFR", 14, 16)]),
    ("04-recognition", 4, [("main", 20.5, 24.5)]),
    ("05-confirm", 7, [("main", 24.5, 30.5)]),
    ("06-knowledge", 10, [("main", 35.5, 39.5),
                           ("knowledge", 48, 48.1), ("knowledge", 68, 70)]),
    ("07-recommend", 12, [("main", 43.5, 55.5)]),
    ("08-nutrition-hero", 19, [("card", 0, 19)]),
    ("09-steps-hero", 24, [("main", 693, 717)]),
    ("10-nutrition-revisit", 10, [("card", 23, 33)]),
    # Begin after the native player cover clears; all 18 seconds show playback.
    ("11-cooking-video", 18, [("video", 116, 134)]),
    ("12-return", 4, [("video", 169, 171), ("card", 0, 2)]),
]


def run(*args: str) -> None:
    subprocess.run(args, check=True, stdout=subprocess.DEVNULL)


def count_frames(path: Path) -> int:
    output = subprocess.check_output([
        "ffprobe", "-v", "error", "-select_streams", "v:0",
        "-count_frames", "-show_entries", "stream=nb_read_frames",
        "-of", "default=noprint_wrappers=1:nokey=1", str(path),
    ], text=True).strip()
    return int(output)


def frame_filter(shot: str, source: str) -> str:
    # Reset each source interval's PTS, so hero boxes use shot-local time.
    if source == "photoCFR":
        return "setpts=PTS-STARTPTS,fps=30,scale=1920:1080:flags=lanczos,setsar=1"
    base = "setpts=PTS-STARTPTS,transpose=clock,fps=30,scale=1440:1080:flags=lanczos,"
    base += "pad=1920:1080:240:0:color=0xFFF9F1,setsar=1"
    purple = "0x744B79"
    if shot in ("08-nutrition-hero", "10-nutrition-revisit"):
        # Measured on the actual first 番茄炒蛋 card, with a 10px clear margin.
        start = 5 if shot.startswith("08") else 1
        stop = 18 if shot.startswith("08") else 9
        base += (f",drawbox=x=700:y=388:w=300:h=48:color={purple}@0.95:"
                 f"t=3:enable='between(t,{start},{stop})'")
    elif shot == "09-steps-hero":
        # Step 1 shows washing + parent knife work; step 2 shows parent heat.
        base += (f",drawbox=x=470:y=127:w=570:h=75:color={purple}@0.95:"
                 "t=3:enable='between(t,7,15)'")
        base += (f",drawbox=x=470:y=280:w=555:h=75:color={purple}@0.95:"
                 "t=3:enable='between(t,15,23)'")
    return base


def piece(shot: str, index: int, source: str, start: float, end: float,
          pad_seconds: int = 0) -> Path:
    outfile = PIECES / f"{shot}-{index:02d}.mp4"
    frames = round((end - start + pad_seconds) * FPS)
    filt = frame_filter(shot, source)
    if pad_seconds:
        # Bound the decoded source interval *inside* the filter. Output-side
        # -t alone would continue reading the VFR recording during a hold.
        source_duration = end - start
        filt = (f"setpts=PTS-STARTPTS,trim=duration={source_duration},"
                "setpts=PTS-STARTPTS," +
                filt.removeprefix("setpts=PTS-STARTPTS,"))
        filt += f",tpad=stop_mode=clone:stop_duration={pad_seconds}"
    run("ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
        # -t is an output bound: an input-side -t can stop at a distant
        # Simulator keyframe before a late VFR source interval is decoded.
        "-ss", str(start), "-i", str(RAW[source]),
        "-t", str(end-start+pad_seconds),
        "-vf", filt, "-frames:v", str(frames), "-an",
        "-c:v", "libx264", "-preset", "veryfast", "-crf", "18",
        "-pix_fmt", "yuv420p", "-r", "30", "-movflags", "+faststart",
        str(outfile))
    actual = count_frames(outfile)
    if actual != frames:
        raise RuntimeError(f"{outfile.name}: {actual} frames, expected {frames}")
    return outfile


def concat(files: list[Path], out: Path) -> None:
    if len(files) == 1:
        out.write_bytes(files[0].read_bytes())
        return
    listfile = out.with_suffix(".concat.txt")
    listfile.write_text("".join(f"file '{f.resolve()}'\n" for f in files))
    run("ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
        "-f", "concat", "-safe", "0", "-i", str(listfile),
        "-c", "copy", "-movflags", "+faststart", str(out))


def school_card() -> Path:
    static = Image.open(ROOT / "styleframes" / "05-school-endcard.png").convert("RGB")
    # Split only the author credit from the approved school styleframe. The
    # official logo remains pixel-for-pixel from the supplied source artwork.
    credit = static.crop((590, 805, 1330, 915)).convert("RGBA")
    background = static.getpixel((100, 850))
    pixels = credit.load()
    for y in range(credit.height):
        for x in range(credit.width):
            r, g, b, _ = pixels[x, y]
            distance = max(abs(r-background[0]), abs(g-background[1]), abs(b-background[2]))
            pixels[x, y] = (r, g, b, min(255, max(0, (distance-9)*20)))
    base = static.copy()
    # Preserve the existing line at y795; the source area below it is uniform.
    from PIL import ImageDraw
    ImageDraw.Draw(base).rectangle((590, 805, 1330, 915), fill=background)
    base_path = POST / "school-card-base.png"
    credit_path = POST / "school-card-credit.png"
    base.save(base_path)
    credit.save(credit_path)
    outfile = SHOTS / "13-school-endcard.mp4"
    # Credit starts at 1.2 seconds and resolves by 1.8, leaving 1.2s still.
    run("ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
        "-loop", "1", "-framerate", "30", "-i", str(base_path),
        "-loop", "1", "-framerate", "30", "-i", str(credit_path),
        "-filter_complex",
        "[1:v]format=rgba,fade=t=in:st=1.2:d=0.6:alpha=1[credit];"
        "[0:v][credit]overlay=x=590:y=805:shortest=1,format=yuv420p[v]",
        "-map", "[v]", "-frames:v", "90", "-an", "-c:v", "libx264",
        "-preset", "veryfast", "-crf", "18", "-r", "30", str(outfile))
    if count_frames(outfile) != 90:
        raise RuntimeError("School card must have exactly 90 frames")
    return outfile


def main() -> None:
    PIECES.mkdir(parents=True, exist_ok=True)
    SHOTS.mkdir(parents=True, exist_ok=True)
    all_shots = []
    manifest = []
    cursor = 0
    for name, seconds, sources in PLAN:
        files = []
        for i, (source, start, end) in enumerate(sources):
            hold = 1 if name == "05-confirm" and i == len(sources)-1 else 0
            if name == "02-language" and i == len(sources)-1:
                # Source recording ends just after the Chinese chat reappears;
                # hold that genuine final frame so the shot lands in Chinese.
                hold = 0.9
            if name == "06-knowledge" and i == 1:
                # Keep the genuine nutrition popup readable while the child
                # describes its contents; the source VFR scroll is too fast.
                hold = 3.9
            files.append(piece(name, i, source, start, end, hold))
        out = SHOTS / f"{name}.mp4"
        concat(files, out)
        frames = count_frames(out)
        if frames != seconds*FPS:
            raise RuntimeError(f"{name} has {frames} frames, expected {seconds*FPS}")
        all_shots.append(out)
        manifest.append({"shot": name, "inFrame": cursor, "outFrame": cursor+frames,
                         "durationSeconds": seconds, "sourceIntervals": sources,
                         "output": str(out)})
        cursor += frames
        print(f"{name}: {frames} frames ({cursor/FPS:.1f}s)", flush=True)
    expected_product_frames = sum(seconds for _, seconds, _ in PLAN) * FPS
    if cursor != expected_product_frames:
        raise RuntimeError(f"Product picture lock is {cursor} frames, expected {expected_product_frames}")
    card = school_card()
    all_shots.append(card)
    manifest.append({"shot": "13-school-endcard", "inFrame": cursor,
                     "outFrame": cursor+90, "durationSeconds": 3,
                     "source": "approved official logo and school styleframe",
                     "output": str(card)})
    concat(all_shots, PLATE)
    if count_frames(PLATE) != cursor+90:
        raise RuntimeError("Final picture lock has an unexpected frame count")
    (POST / "rhythm" / "timeline.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2))
    print(f"picture lock: {PLATE} ({cursor/FPS+3:.1f}s)")


if __name__ == "__main__":
    main()
