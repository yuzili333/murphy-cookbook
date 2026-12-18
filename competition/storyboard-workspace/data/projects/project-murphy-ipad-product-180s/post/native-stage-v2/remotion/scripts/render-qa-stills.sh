#!/bin/zsh
set -euo pipefail

mkdir -p out/qa
frames=(60 300 600 900 1125 1290 1530 1860 2325 2970 3480 3900 4230 4365 4490)
for i in {1..15}; do
  frame=${frames[$i]}
  name=$(printf "shot-%02d.png" "$i")
  npx remotion still src/index.ts MurphyNativeStageV2 "out/qa/$name" --frame="$frame" --log=error
done
