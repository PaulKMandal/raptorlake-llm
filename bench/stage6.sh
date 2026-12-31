#!/bin/bash
# stage6.sh [LOG]: after the job writing LOG, looks for settings that stay correct with a prompt that nearly fills 32K,
# with asynchronous graphics work off, so that less than 20 seconds of it is waiting at a time (plans 08-safe-*).
cd "$(dirname "$0")/.."; n=0
if [ -n "$1" ]; then until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 21600 ] || { echo "gave up waiting for $1"; exit 1; }; done; fi
for m in qwen36-iq4 lfm25; do
  echo "=== safe settings $m"; bench/serve.py bench/plans/08-safe-$m.json --rounds 1 --asks prose --text $HOME/llm-work/long.txt 2>&1; dev/autosave.sh >/dev/null 2>&1
done
