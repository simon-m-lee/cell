#!/usr/bin/env bash
# Converts the captured MP4 into the animated GIF that ships in the
# cell_memory README: two-pass palette, 960 px wide, ~12 fps.
#
#   ./make_gif.sh demo_capture.mp4
#
# The GIF lands next to this script; copy it to
# packages/cell_memory/doc/live-demo.gif (plus doc/live-demo.png as the
# static fallback: `ffmpeg -i demo_capture.mp4 -frames:v 1 ...`).
#
# Like record.sh, honor a portable full ffmpeg via FFMPEG:
#   FFMPEG="D:/opt/ffmpeg/ffmpeg.exe" ./make_gif.sh demo_capture.mp4
#
# Note: record.sh also uses an OUT variable. If a leaked OUT points at
# the source MP4, this script ignores it and writes live-demo.gif.
set -euo pipefail

SRC=${1:-demo_capture.mp4}
WIDTH=${WIDTH:-960}
FPS=${FPS:-12}
OUT=${OUT:-live-demo.gif}
FFMPEG=${FFMPEG:-ffmpeg}

if [ "$OUT" = "$SRC" ]; then
  echo "note: OUT points at the source file; writing live-demo.gif instead"
  OUT="live-demo.gif"
fi

echo "palette + gif: $SRC -> $OUT"
"$FFMPEG" -y -i "$SRC" -vf "fps=${FPS},scale=${WIDTH}:-1:flags=lanczos,palettegen" -update 1 palette.png
"$FFMPEG" -y -i "$SRC" -i palette.png -lavfi "fps=${FPS},scale=${WIDTH}:-1:flags=lanczos [x]; [x][1:v] paletteuse" "$OUT"
rm -f palette.png
echo "done: $OUT ($(du -h "$OUT" | cut -f1))"
