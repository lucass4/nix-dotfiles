#!/bin/bash
# Run from the Intel host. This loads the encoder twice to avoid a media fixture.
set -euo pipefail
cd "$(dirname "$0")/.."
pkg=$(nix build --no-link --no-write-lock-file --print-out-paths \
  .#darwinConfigurations.lucass-MacBook-Pro.config.mediaServer.jellyfin.package)
ffmpeg=(/usr/bin/sudo -u _jellyfin "$pkg/tools/ffmpeg" -nostdin -loglevel error)
/usr/bin/sudo -v
/usr/bin/curl -fsS http://127.0.0.1:8096/health
echo
start=$SECONDS
"${ffmpeg[@]}" -re -f lavfi -i testsrc2=size=1920x1080:rate=30 -frames:v 2700 \
  -c:v h264_videotoolbox -allow_sw 0 -b:v 8M -f mpegts pipe:1 |
  "${ffmpeg[@]}" -progress pipe:1 -hwaccel videotoolbox \
    -hwaccel_output_format videotoolbox_vld -f mpegts -i pipe:0 \
    -vf scale_vt=w=1280:h=720 -c:v h264_videotoolbox -allow_sw 0 \
    -b:v 4M -f null - |
  /usr/bin/awk -F= '
    $1 == "frame" { frames=$2 }
    $1 == "drop_frames" { dropped=$2 }
    $1 == "speed" { speed=$2 }
    $1 == "progress" && $2 == "end" { done=1 }
    END {
      print "frames",frames,"dropped",dropped,"speed",speed
      if (!done || frames != 2700 || dropped != 0) exit 1
    }'
echo "Elapsed $((SECONDS-start)) seconds"
/usr/bin/pmset -g therm
/usr/bin/curl -fsS http://127.0.0.1:8096/health
echo
