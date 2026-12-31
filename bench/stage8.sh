#!/bin/bash
# stage8.sh [LOG]: after the job writing LOG, the graphics patch at its strictest (wait after every submission) for qwen36-iq4.
cd "$(dirname "$0")/.."; n=0
if [ -n "$1" ]; then until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 21600 ] || { echo "gave up waiting for $1"; exit 1; }; done; fi
echo "=== drain 1 qwen36-iq4"; bench/serve.py bench/plans/10-drain1-qwen36-iq4.json --rounds 1 --asks prose --text $HOME/llm-work/long.txt 2>&1; dev/autosave.sh >/dev/null 2>&1
