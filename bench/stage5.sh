#!/bin/bash
# stage5.sh [LOG]: after the job writing LOG, a prompt that nearly fills 32K, with large and small batches (plans 07-long-*).
# Large batches need more memory and could hit the graphics driver's time limit; that shows here if anywhere.
cd "$(dirname "$0")/.."; n=0
if [ -n "$1" ]; then until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 21600 ] || { echo "gave up waiting for $1"; exit 1; }; done; fi
for m in qwen36-iq4 lfm25; do
  echo "=== long prompt $m"; bench/serve.py bench/plans/07-long-$m.json --rounds 1 --asks prose --text $HOME/llm-work/long.txt 2>&1; dev/autosave.sh >/dev/null 2>&1
done
