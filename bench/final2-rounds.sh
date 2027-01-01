#!/bin/bash
# final2-rounds.sh [FIRST-ROUND 0-5]: the six rounds with the originals in every round (plans: bench/plans2-rounds.py), then the variants that failed
# before (bench/final2-failed.sh). Runs that have a result are not repeated, so it takes over from final2.sh and goes on after a pause.
cd "$(dirname "$0")/.." || exit 1
H=$HOME/llm-work/heldout; S="--asks prose --warmup --fixed --idle 20"
bench/power.py 2 || { echo "NO POWER DATA, not started"; exit 1; }
[ "$(cat /sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw)" = 15000000 ] || { echo "limit is not 15 W"; exit 1; }
[ -f results/final2-rounds-setup.txt ] || { date; git rev-parse HEAD; podman images --no-trunc --format '{{.Repository}}:{{.Tag}} {{.ID}}' | grep webui-local; sha256sum bench/*.py bench/plans/final2-r*.json ABLATION.md; } >results/final2-rounds-setup.txt
for t in $(seq "${1:-0}" 5); do for m in qwen36-iq4 lfm25; do for k in short long; do
  bench/serve.py bench/plans/final2-r$t-$k-$m.json --rounds 1 --first "$t" $S --rotate "$H/prose-$k.txt,$H/code-$k.txt,$H/chat-$k.txt" --out final2-$k-$m
done; MSG="Final tests, round $((t+1)) of 6, $m" dev/autosave.sh | head -1; done; done
exec bench/final2-failed.sh
