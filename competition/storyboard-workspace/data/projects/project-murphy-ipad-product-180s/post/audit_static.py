"""Report visually static spans in the product picture lock (no subtitles)."""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageStat

ROOT = Path(__file__).resolve().parents[1]
version = sys.argv[1] if len(sys.argv) > 1 else "original"
post = ROOT / "post" / ("rhythm" if version == "rhythm" else "")
PLATE = post / ("murphy-ipad-rhythm-picture-lock.mp4" if version == "rhythm" else "murphy-ipad-183s-picture-lock.mp4")
TIMELINE = json.loads((post / "timeline.json").read_text())
FPS = 2
WIDTH, HEIGHT = 288, 180

data = subprocess.check_output([
    "ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(PLATE),
    "-vf", f"fps={FPS},crop=1440:900:240:60,scale={WIDTH}:{HEIGHT},format=gray",
    "-f", "rawvideo", "-pix_fmt", "gray", "-",
])
stride = WIDTH * HEIGHT
images = [Image.frombytes("L", (WIDTH, HEIGHT), data[i:i+stride])
          for i in range(0, len(data), stride) if len(data[i:i+stride]) == stride]
means = [None]
for previous, current in zip(images, images[1:]):
    means.append(ImageStat.Stat(ImageChops.difference(previous, current)).mean[0])


def spans(threshold: float = 0.17, minimum: float = 2.5):
    start = None
    for index in range(1, len(means)):
        still = means[index] is not None and means[index] <= threshold
        if still and start is None:
            start = index - 1
        if not still and start is not None:
            end = index - 1
            if (end - start) / FPS >= minimum:
                yield start / FPS, end / FPS
            start = None
    if start is not None:
        end = len(means) - 1
        if (end - start) / FPS >= minimum:
            yield start / FPS, end / FPS


print(f"Samples: {len(images)}, {PLATE.name} at {FPS} fps")
for first, last in spans():
    shot = next((s["shot"] for s in TIMELINE if s["inFrame"] / 30 <= first < s["outFrame"] / 30), "?")
    print(f"{first:6.1f}–{last:6.1f}  {last-first:4.1f}s  {shot}")

for shot in TIMELINE[:12]:
    a = shot["inFrame"] // 15
    b = shot["outFrame"] // 15
    value = [v for v in means[a+1:b] if v is not None]
    print(f"{shot['shot']:24s} motion-score median={sorted(value)[len(value)//2]:.3f} ")
