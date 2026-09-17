"""Make a review contact sheet from the native Jianying export."""

from __future__ import annotations

import io
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
MOVIE = ROOT / "exports" / "小墨菲-iPad-141s-节奏优化终版.mp4"
OUT = Path(__file__).parent / "qa-contact.jpg"
TIMES = [18, 22, 25, 28, 29, 30, 31, 32, 33, 34, 35, 37, 40, 41, 44,
         45, 49, 51, 52, 56, 58, 63, 68, 72, 82, 89, 97, 106, 116,
         120, 134, 138, 139, 140]
W, H, COLS = 384, 216, 4
if len(sys.argv) > 1 and sys.argv[1] == "raw-photo":
    MOVIE = ROOT / "media" / "attempt-03-fresh-tomato.mp4"
    OUT = Path(__file__).parent / "qa-raw-photo.jpg"
    TIMES = [x / 2 for x in range(16, 49)]
if len(sys.argv) > 1 and sys.argv[1] == "piece-photo":
    MOVIE = ROOT / "post" / "rhythm" / "pieces" / "03-photo-01.mp4"
    OUT = Path(__file__).parent / "qa-piece-photo.jpg"
    TIMES = [0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5]
if len(sys.argv) > 1 and sys.argv[1] == "original-photo":
    MOVIE = ROOT / "post" / "shots" / "03-photo.mp4"
    OUT = Path(__file__).parent / "qa-original-photo.jpg"
    TIMES = [0, 2, 4, 6, 8, 10, 12, 14, 15, 15.5]
if len(sys.argv) > 1 and sys.argv[1] == "picture":
    MOVIE = ROOT / "post" / "rhythm" / "murphy-ipad-rhythm-picture-lock.mp4"
    OUT = Path(__file__).parent / "qa-picture-transition.jpg"
    TIMES = [20, 22, 24, 26, 28, 29, 30, 31, 32, 33, 34, 35, 36, 40, 41]

canvas = Image.new("RGB", (W * COLS, (H + 27) * ((len(TIMES) + COLS - 1) // COLS)), "white")
draw = ImageDraw.Draw(canvas)
for index, t in enumerate(TIMES):
    output = subprocess.check_output([
        "ffmpeg", "-hide_banner", "-loglevel", "error", "-ss", str(t),
        "-i", str(MOVIE), "-frames:v", "1", "-vf", f"scale={W}:{H}",
        "-f", "image2pipe", "-vcodec", "png", "-",
    ])
    frame = Image.open(io.BytesIO(output)).convert("RGB")
    x, y = (index % COLS) * W, (index // COLS) * (H + 27)
    canvas.paste(frame, (x, y + 27))
    draw.text((x + 10, y + 6), f"{int(t // 60):02d}:{t % 60:04.1f}", fill="black")
canvas.save(OUT, quality=88)
print(OUT)
