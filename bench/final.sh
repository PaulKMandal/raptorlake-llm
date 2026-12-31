#!/bin/bash
# final.sh [FIRST-ROUND]: the final tests of ABLATION.md. 12 rounds of short and 6 of long texts for both models, every setup once per round in random order.
# Six turns of: two short rounds and one long round for each model, so that stopping early still leaves balanced data. Continue with FIRST-ROUND (0 to 5).
cd "$(dirname "$0")/.." || exit 1
H=$HOME/llm-work/heldout
bench/power.py 2 || { echo "NO POWER DATA, not started"; exit 1; }
[ -f results/final-setup.txt ] || { date; uname -r; git rev-parse HEAD; git -C "$HOME/llm-work/webui-local" rev-parse HEAD; podman images --no-trunc --format '{{.Repository}}:{{.Tag}} {{.ID}}' | grep webui-local
  grep -H . /sys/class/powercap/intel-rapl*/constraint_0_power_limit_uw; tuned-adm active; sha256sum bench/*.py bench/plans/final-*.json ABLATION.md; } >results/final-setup.txt 2>/dev/null
for t in $(seq "${1:-0}" 5); do for m in qwen36-iq4 lfm25; do
  bench/serve.py bench/plans/final-$m.json --rounds 2 --first $((2*t)) --asks prose --warmup --fixed --idle 20 --rotate "$H/prose-short.txt,$H/code-short.txt,$H/chat-short.txt" --out final-short-$m
  bench/serve.py bench/plans/final-$m.json --rounds 1 --first "$t" --asks prose --warmup --fixed --idle 20 --rotate "$H/prose-long.txt,$H/code-long.txt,$H/chat-long.txt" --out final-long-$m
  MSG="Final tests, turn $((t+1)) of 6, $m" dev/autosave.sh | head -1
done; done
