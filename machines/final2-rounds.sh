#!/bin/bash
# final2-rounds.sh SUFFIX [ROUND 0-5]: bench/final2-rounds.sh on another computer. Replaces machines/final2.sh. Then the variants that failed before.
# Runs that have a result are not repeated. Output in results/final2-SUFFIX.log
cd "$(dirname "$0")/.." || exit 1
S=${1:?suffix, for example i7-1370p}; H=$HOME/llm-work/heldout
bench/power.py 2 | grep -q chip || { echo "NO POWER DATA, not started. Run machines/setup.sh again."; exit 1; }
for m in qwen36-iq4 lfm25; do for f in r0-short r5-long long-failed; do [ -f "bench/plans/final2-$f-$m-$S.json" ] || { echo "plan final2-$f-$m-$S.json is missing"; exit 1; }; done; done
[ -f "results/final2-setup-$S.txt" ] || { git rev-parse HEAD; podman images --no-trunc --format '{{.Repository}}:{{.Tag}} {{.ID}}' | grep -E 'webui-local|llm-dev'
  sha256sum bench/*.py bench/plans/final2-*-"$S".json ABLATION.md; machines/record.sh; } >"results/final2-setup-$S.txt" 2>&1
exec >>"results/final2-$S.log" 2>&1
run(){ # plan kind first out
  bench/serve.py "bench/plans/$1.json" --rounds 1 --first "$3" --asks prose --warmup --fixed --idle 20 --rotate "$H/prose-$2.txt,$H/code-$2.txt,$H/chat-$2.txt" --out "$4"; }
for t in $(seq "${2:-0}" 5); do for m in qwen36-iq4 lfm25; do
  for k in short long; do run "final2-r$t-$k-$m-$S" $k "$t" "final2-$k-$m-$S"; done; echo "$(date) round $((t+1)) of 6, $m done"
done; done
for t in 0 1; do for m in qwen36-iq4 lfm25; do run "final2-long-failed-$m-$S" long "$t" "final2-long-failed-$m-$S"; done; done
echo "$(date) variants that failed before done"
