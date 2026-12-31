#!/bin/bash
# pipeline.sh [LOG]: waits until the job writing LOG has finished, builds the patched variants, then compares them.
# Benchmarks run one at a time: two at once would measure each other.
cd "$(dirname "$0")/.."; W=$HOME/llm-work; n=0
if [ -n "$1" ]; then until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 7200 ] || { echo "gave up waiting for $1"; exit 1; }; done; fi
b() { podman run --rm --security-opt label=disable -v $W:/w localhost/llm-dev /w/build.sh "$@" || { echo "FAILED $1"; tail -15 $W/build/$1.log; }; }
for v in vnni mmid hybrid; do b $v src-$v gcc g++ -DGGML_VULKAN=OFF; done
for m in lfm25 qwen36-iq4; do
  echo "=== patches $m"; bench/run.py bench/plans/03-patches-$m.json --rounds 3 2>&1; dev/autosave.sh >/dev/null 2>&1
done
