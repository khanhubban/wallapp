#!/bin/bash
# Renders the app icon PNGs (1024 x 1024, opaque) with headless Chrome. Usage: ./render.sh <outdir>
set -e
cd "$(dirname "$0")"; OUT=${1:-out}; mkdir -p "$OUT"
PORT=8791; python3 -m http.server $PORT >/dev/null 2>&1 & SRV=$!; trap "kill $SRV" EXIT; sleep 1
CH="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
for v in light dark tinted; do
  "$CH" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --window-size=1024,1024 \
    --virtual-time-budget=3000 --user-data-dir="$(mktemp -d)" --screenshot="$OUT/icon-$v.png" "http://127.0.0.1:$PORT/render.html?v=$v" >/dev/null 2>&1
  # Drop the alpha channel: App Store icons must be opaque.
  sips -s format jpeg "$OUT/icon-$v.png" --out "$OUT/tmp.jpg" >/dev/null && sips -s format png "$OUT/tmp.jpg" --out "$OUT/icon-$v.png" >/dev/null && rm "$OUT/tmp.jpg"
done
ls -la "$OUT"
