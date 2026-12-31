#!/bin/bash
# stage2.sh [LOG]: after the job writing LOG, builds src-best and the app image with newer Mesa under a test tag, then runs
# the plans 04-real-*. The running app and its image are left alone.
cd "$(dirname "$0")/.."; W=$HOME/llm-work; n=0
if [ -n "$1" ]; then until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 7200 ] || { echo "gave up waiting for $1"; exit 1; }; done; fi
podman run --rm --security-opt label=disable -v $W:/w localhost/llm-dev /w/build.sh best src-best gcc g++ -DGGML_VULKAN=OFF || { tail -15 $W/build/best.log; exit 1; }
podman build -t localhost/webui-local-models:mesa26 -f $W/webui-local/server/Containerfile $W/webui-local >$W/build/image.log 2>&1 && echo "built app image" || { echo "FAILED app image"; tail -15 $W/build/image.log; }
for m in lfm25 qwen36-iq4; do
  echo "=== real text $m"; bench/serve.py bench/plans/04-real-$m.json --rounds 1 2>&1; dev/autosave.sh >/dev/null 2>&1
done
