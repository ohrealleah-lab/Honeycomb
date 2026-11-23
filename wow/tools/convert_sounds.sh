#!/bin/sh
# Converts the app's sounds (mac/src/*.aiff) to .mp3 for WoW, which only plays .ogg and
# .mp3. Run from anywhere:  sh wow/tools/convert_sounds.sh   (needs ffmpeg with LAME)
set -e
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="$ROOT/wow/Honeycomb/Media/Sounds"
mkdir -p "$OUT"
for name in shuffle snap victory; do
    ffmpeg -loglevel error -y -i "$ROOT/mac/src/$name.aiff" -codec:a libmp3lame -q:a 2 "$OUT/$name.mp3"
    echo "wrote wow/Honeycomb/Media/Sounds/$name.mp3"
done
