#!/bin/bash
# stage7.sh [LOG]: after the job writing LOG, builds src-drain (waits every few submissions, so that i915 does not cancel
# work after 20 seconds) and tests large batches with a short and with a long prompt.
cd "$(dirname "$0")/.."; W=$HOME/llm-work; n=0
if [ -n "$1" ]; then until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 21600 ] || { echo "gave up waiting for $1"; exit 1; }; done; fi
podman run --rm --security-opt label=disable -v $W:/w localhost/llm-dev /w/build.sh drain src-drain gcc g++ -DGGML_VULKAN=ON || { tail -25 $W/build/drain.log; exit 1; }
for m in lfm25 qwen36-iq4; do
  for text in bench/text.txt $W/long.txt; do
    echo "=== drain $m $(basename $text)"; bench/serve.py bench/plans/09-drain-$m.json --rounds 1 --asks prose --text $text 2>&1
  done; dev/autosave.sh >/dev/null 2>&1
done
