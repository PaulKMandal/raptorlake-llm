#!/bin/bash
# final2.sh SUFFIX [ROUND 0-5]: the shorter design (bench/final2.sh) on another computer, after turns 1 and 2 of machines/final.sh. Output in results/final2-SUFFIX.log
cd "$(dirname "$0")/.." || exit 1
S=${1:?suffix, for example i7-1370p}; H=$HOME/llm-work/heldout
bench/power.py 2 | grep -q chip || { echo "NO POWER DATA, not started. Run machines/setup.sh again."; exit 1; }
[ -f "results/final2-setup-$S.txt" ] || { git rev-parse HEAD; podman images --no-trunc --format '{{.Repository}}:{{.Tag}} {{.ID}}' | grep -E 'webui-local|llm-dev'
  sha256sum bench/*.py bench/plans/final2-*-"$S".json ABLATION.md; machines/record.sh; } >"results/final2-setup-$S.txt" 2>&1
exec >>"results/final2-$S.log" 2>&1
O="--asks prose --warmup --fixed --idle 20"; SH="$H/prose-short.txt,$H/code-short.txt,$H/chat-short.txt"; LO="$H/prose-long.txt,$H/code-long.txt,$H/chat-long.txt"
for t in $(seq "${2:-0}" 5); do for m in qwen36-iq4 lfm25; do
  bench/serve.py "bench/plans/final2-short-$m-$S.json" --rounds 1 --first "$t" $O --rotate "$SH" --out "final2-short-$m-$S"
  bench/serve.py "bench/plans/final2-long-$m-$S.json" --rounds 1 --first "$t" $O --rotate "$LO" --out "final2-long-$m-$S"
  [ "$t" != 2 ] || bench/serve.py "bench/plans/final2-long-box-$m-$S.json" --rounds 1 --first 2 $O --rotate "$LO" --out "final2-long-box-$m-$S"
  echo "$(date) round $((t+1)) of 6, $m done"
done; done
