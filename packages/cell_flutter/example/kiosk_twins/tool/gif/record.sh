#!/usr/bin/env bash
# Records a Kiosk Twins run into an intermediate MP4.
#
# Windows (primary target):
#   - Launch the demo in recording mode — DEMO_MODE plays the fixed
#     beats (cold boot -> Mock MCP script incl. governance denial ->
#     sync -> verify & replay -> receipts finale) by itself:
#       flutter run -d windows --dart-define=STORE=file --dart-define=DEMO_MODE=true
#   - Wait for the window titled "Kiosk Twins", then run this script.
#     The run takes about 15-20 seconds; DURATION=30 is a safe capture.
#
# The capture uses ffmpeg's gdigrab against the window title. Adjust
# DURATION to the demo run time (the script budgets 45-60 s).
#
# gdigrab needs a standard Windows ffmpeg build (not the minimal builds
# that ship with Krita/TEncoder). When ffmpeg is not on PATH, point
# FFMPEG at a full portable build, e.g.:
#   FFMPEG="D:/opt/ffmpeg/ffmpeg.exe" ./record.sh
set -euo pipefail

DURATION=${DURATION:-30}
OUT=${OUT:-demo_capture.mp4}
FFMPEG=${FFMPEG:-ffmpeg}

echo "Recording Kiosk Twins window for ${DURATION}s -> ${OUT}"
"$FFMPEG" -y \
  -f gdigrab -framerate 15 \
  -i title="Kiosk Twins" \
  -t "$DURATION" \
  -c:v libx264 -preset veryfast -crf 20 \
  "$OUT"
echo "done: $OUT"
