#!/bin/bash
# 시연 영상 녹화 (리눅스 · xvfb): godot/demo_video.gd 플레이를 X 화면째 녹화
# 사용: GODOT=~/godot/godot tools/record_godot_demo.sh
set -e
cd "$(dirname "$0")/.."
mkdir -p build
xvfb-run -a -s "-screen 0 1280x720x24" bash -c '
  ${GODOT:-godot} --path . --rendering-driver opengl3 --resolution 1280x720 --position 0,0 --script godot/demo_video.gd > build/demo_log.txt 2>&1 &
  G=$!
  sleep 4
  ffmpeg -loglevel error -y -f x11grab -video_size 1280x720 -framerate 30 -i $DISPLAY -c:v libx264 -preset veryfast -crf 18 -pix_fmt yuv420p build/demo_raw.mp4 &
  F=$!
  T0=$(date +%s.%N)
  wait $G
  kill -INT $F; wait $F || true
  echo "REC_START_EPOCH $T0" >> build/demo_log.txt
'
grep -E "^SEG|smoke ok|실패" build/demo_log.txt | tail -5
