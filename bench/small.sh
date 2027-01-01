#!/bin/bash
# small.sh [MODEL...]: before/after on smaller models nobody tuned for: three short and three long texts, once each, both setups in random order
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
[ "$(cat /sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw)" = 15000000 ] || { echo "limit is not 15 W"; exit 1; }
H=$HOME/llm-work/heldout; [ $# -gt 0 ] || set -- minicpm5-15b qwen35-9b gemma4-e4b
for m in "$@"; do for k in short long; do
  bench/serve.py bench/plans/small-$m.json --rounds 3 --asks prose --warmup --fixed --idle 20 --rotate "$H/prose-$k.txt,$H/code-$k.txt,$H/chat-$k.txt" --out small-$k-$m
done; MSG="Smaller models, before and after: $m" dev/autosave.sh | head -1; done
