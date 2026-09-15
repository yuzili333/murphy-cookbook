#!/bin/zsh
set -euo pipefail

out_dir="${0:A:h}/../public/audio/dialogue"
mkdir -p "$out_dir/aiff"

child_voice='Flo (中文（中国大陆）)'
father_voice='Reed (中文（中国大陆）)'
mother_voice='Sandy (中文（中国大陆）)'
app_voice='Tingting'

make_line() {
  local id="$1"
  local voice="$2"
  local rate="$3"
  local line="$4"
  say -v "$voice" -r "$rate" -o "$out_dir/aiff/$id.aiff" "$line"
  ffmpeg -hide_banner -loglevel error -y -i "$out_dir/aiff/$id.aiff" \
    -af "highpass=f=90,lowpass=f=14500,loudnorm=I=-18:TP=-2:LRA=7" \
    -codec:a libmp3lame -b:a 192k "$out_dir/$id.mp3"
}

make_line c01 "$child_voice" 218 '妈妈，番茄怎么还有叶子味？'
make_line c02 "$child_voice" 218 '它跟鸡蛋，能变成什么？'
make_line f01 "$father_voice" 185 '先别问我。'
make_line c03 "$child_voice" 220 '那问它。'
make_line c04 "$child_voice" 205 '番茄、鸡蛋……还有青菜。'
make_line c05 "$child_voice" 215 '番茄也怕冷？'
make_line f02 "$father_voice" 182 '跟谁学的？'
make_line c06 "$child_voice" 218 '反正不是我。'
make_line c07 "$child_voice" 215 '这个。'
make_line f03 "$father_voice" 182 '为什么？'
make_line c08 "$child_voice" 215 '篮子里都有。'
make_line m01 "$mother_voice" 188 '那先看看，谁上灶。'
make_line c09 "$child_voice" 210 '热锅——'
make_line m02 "$mother_voice" 188 '这行归我。'
make_line c10 "$child_voice" 215 '那洗菜归我。'
make_line a01 "$app_voice" 180 '番茄炒蛋。Tomato scrambled eggs.'
make_line f04 "$father_voice" 170 'Tomato scrambled eggs.'
make_line c11 "$child_voice" 210 '你还是负责吃吧。'
make_line c12 "$child_voice" 210 '等一下。先下番茄。'
make_line m03 "$mother_voice" 188 '导演，盘子呢？'
make_line c13 "$child_voice" 220 '早好了。'
make_line f05 "$father_voice" 170 '嗯……少了一样。'
make_line c14 "$child_voice" 215 '少什么？'
make_line f06 "$father_voice" 175 '第二盘。'
