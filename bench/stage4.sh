#!/bin/bash
# stage4.sh [LOG]: after the job writing LOG, fine-tunes the graphics settings with the test image (plans 06-gpu-*).
cd "$(dirname "$0")/.."; n=0
if [ -n "$1" ]; then until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 21600 ] || { echo "gave up waiting for $1"; exit 1; }; done; fi
for m in qwen36-iq4 lfm25; do
  echo "=== graphics $m"; bench/serve.py bench/plans/06-gpu-$m.json --rounds 2 2>&1; dev/autosave.sh >/dev/null 2>&1
done
