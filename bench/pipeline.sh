#!/bin/bash
# Waits for running builds and downloads, builds the patched variants, then benchmarks. Benchmarks run one at a time:
# two at once would measure each other.
cd "$(dirname "$0")/.."; W=$HOME/llm-work; M=$HOME/.local/share/webui-local/models
builds_done() { [ -x $W/build/gcc-new/bin/llama-bench ] && [ -x $W/build/gcc-new/bin/llama-server ] && ! pgrep -x ninja >/dev/null; }
wait_for() { local n=0; until "$@"; do sleep 5; n=$((n+5)); [ $n -lt 7200 ] || { echo "gave up waiting for: $*"; return 1; }; done; }
wait_for builds_done || exit 1
b() { podman run --rm --security-opt label=disable -v $W:/w localhost/llm-dev /w/build.sh "$@" || { echo "FAILED $1"; tail -15 $W/build/$1.log; }; }
b vnni src-vnni gcc g++ -DGGML_VULKAN=OFF & b mmid src-mmid gcc g++ -DGGML_VULKAN=OFF & wait
wait_for podman image exists localhost/webui-local-models || exit 1
for m in lfm25 qwen36-iq4; do
  [ $m = lfm25 ] || wait_for test -e $M/qwen3.6-iq4/Qwen3.6-35B-A3B-UD-IQ4_XS.gguf || exit 1
  for step in "serve 01-baseline" "run 02-threads" "run 03-patches"; do set -- $step
    echo "=== $2 $m"; bench/$1.py bench/plans/$2-$m.json --rounds 2 2>&1; dev/autosave.sh >/dev/null 2>&1
  done
done
