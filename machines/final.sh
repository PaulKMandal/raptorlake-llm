#!/bin/bash
# final.sh SUFFIX [TURN 0-5]: the final tests of ABLATION.md on another computer; same turns as bench/final.sh, results in results/final-*-SUFFIX.jsonl
cd "$(dirname "$0")/.." || exit 1
S=${1:?suffix, for example i7-1370p}; H=$HOME/llm-work/heldout
bench/power.py 2 | grep -q chip || { echo "NO POWER DATA, not started. Run machines/setup.sh again."; exit 1; }
[ -f "results/final-setup-$S.txt" ] || { git rev-parse HEAD; podman images --no-trunc --format '{{.Repository}}:{{.Tag}} {{.ID}}' | grep -E 'webui-local|llm-dev'
  sha256sum bench/*.py bench/plans/final-*-"$S".json ABLATION.md; machines/record.sh; } >"results/final-setup-$S.txt" 2>&1
for t in $(seq "${2:-0}" 5); do for m in qwen36-iq4 lfm25; do
  bench/serve.py "bench/plans/final-$m-$S.json" --rounds 2 --first $((2*t)) --asks prose --warmup --fixed --idle 20 --rotate "$H/prose-short.txt,$H/code-short.txt,$H/chat-short.txt" --out "final-short-$m-$S"
  bench/serve.py "bench/plans/final-$m-$S.json" --rounds 1 --first "$t" --asks prose --warmup --fixed --idle 20 --rotate "$H/prose-long.txt,$H/code-long.txt,$H/chat-long.txt" --out "final-long-$m-$S"
  echo "$(date) turn $((t+1)) of 6, $m done"
done; done
