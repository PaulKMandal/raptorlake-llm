#!/bin/bash
# final2.sh [FIRST-ROUND 0-5]: the shorter design of ABLATION.md. Per round and model: one short and one long text, every setup once in random order;
# round 2 (chat text) also runs the out-of-the-box setups on the long text. Runs that have a result are not repeated.
cd "$(dirname "$0")/.." || exit 1
H=$HOME/llm-work/heldout; S="--asks prose --warmup --fixed --idle 20"
bench/power.py 2 || { echo "NO POWER DATA, not started"; exit 1; }
[ "$(cat /sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw)" = 15000000 ] || { echo "limit is not 15 W"; exit 1; }
[ -f results/final2-setup.txt ] || { date; uname -r; git rev-parse HEAD; git -C "$HOME/llm-work/webui-local" rev-parse HEAD; podman images --no-trunc --format '{{.Repository}}:{{.Tag}} {{.ID}}' | grep webui-local
  grep -H . /sys/class/powercap/intel-rapl*/constraint_0_power_limit_uw; tuned-adm active; sha256sum bench/*.py bench/plans/final2-*.json ABLATION.md; } >results/final2-setup.txt 2>/dev/null
for t in $(seq "${1:-0}" 5); do for m in qwen36-iq4 lfm25; do
  bench/serve.py bench/plans/final2-short-$m.json --rounds 1 --first "$t" $S --rotate "$H/prose-short.txt,$H/code-short.txt,$H/chat-short.txt" --out final2-short-$m
  bench/serve.py bench/plans/final2-long-$m.json --rounds 1 --first "$t" $S --rotate "$H/prose-long.txt,$H/code-long.txt,$H/chat-long.txt" --out final2-long-$m
  [ "$t" != 2 ] || bench/serve.py bench/plans/final2-long-box-$m.json --rounds 1 --first 2 $S --rotate "$H/prose-long.txt,$H/code-long.txt,$H/chat-long.txt" --out final2-long-box-$m
  MSG="Final tests, shorter design, round $((t+1)) of 6, $m" dev/autosave.sh | head -1
done; done
