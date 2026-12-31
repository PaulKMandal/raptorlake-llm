#!/bin/bash
# stage17.sh LOG: after the job that writes LOG, builds what the final tests still need, then tries every setup once on a short unseen text.
# These trials check that the setups work; they are not data.
cd "$(dirname "$0")/.." || exit 1
n=0; until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 5400 ] || exit 1; done
podman run --rm --security-opt label=disable -v "$HOME/llm-work:/w" localhost/llm-dev bash -c 'cmake -S /w/src-newest -B /w/build/newest -G Ninja -DCMAKE_BUILD_TYPE=Release -DGGML_VULKAN=ON >/w/build/newest.log 2>&1 &&
  cmake --build /w/build/newest -j 8 --target llama-server >>/w/build/newest.log 2>&1' && echo "newest llama.cpp built" || { echo "BUILD FAILED"; grep error: "$HOME/llm-work/build/newest.log" | head -5; }
printf 'FROM localhost/webui-local-models:original\nCOPY --from=localhost/webui-local-models:tuned /opt/llama /opt/llama\n' | podman build -q -t localhost/webui-local-models:tuned-oldmesa - >/dev/null && echo "image with the old Mesa built"
for m in qwen36-iq4 lfm25; do bench/serve.py bench/plans/final-$m.json --rounds 1 --asks prose --warmup --fixed --idle 5 --rotate "$HOME/llm-work/heldout/prose-short.txt" --out trial-$m; done
dev/autosave.sh | head -1
