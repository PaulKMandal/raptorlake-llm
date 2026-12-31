#!/bin/bash
# stage3.sh [LOG]: after the job writing LOG, builds src-best with Vulkan and runs the plans 05-placement-*:
# where threads run, and reading prompts on the graphics while writing on the processor.
cd "$(dirname "$0")/.."; W=$HOME/llm-work; n=0
if [ -n "$1" ]; then until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 14400 ] || { echo "gave up waiting for $1"; exit 1; }; done; fi
podman run --rm --security-opt label=disable -v $W:/w localhost/llm-dev /w/build.sh best-vk src-best gcc g++ -DGGML_VULKAN=ON || { tail -15 $W/build/best-vk.log; exit 1; }
for m in lfm25 qwen36-iq4; do
  echo "=== placement $m"; bench/serve.py bench/plans/05-placement-$m.json --rounds 2 --asks prose 2>&1; dev/autosave.sh >/dev/null 2>&1
done
