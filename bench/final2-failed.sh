#!/bin/bash
# final2-failed.sh: after round 6 of bench/final2.sh: the variants that failed on long texts with the old setup, once on each of the same two texts
# with the new one. "wait" as argument: waits until all six rounds are complete, then starts itself as the service llm-final.
cd "$(dirname "$0")/.." || exit 1
if [ "$1" = wait ]; then
  done6(){ python3 -c '
import json
for m in ("qwen36-iq4", "lfm25"):
    for k in ("short", "long"):
        names = set(json.load(open(f"bench/plans/final2-{k}-{m}.json")))
        have = {(r["round"], r["name"]) for r in map(json.loads, open(f"results/final2-{k}-{m}.jsonl"))}
        assert all((n, x) in have for n in range(6) for x in names)' 2>/dev/null; }
  until done6 && ! systemctl --user is-active -q llm-final; do sleep 30; done
  exec systemd-run --user --unit llm-final --collect --property=StandardOutput=append:"$PWD/results/final2.log" --property=StandardError=append:"$PWD/results/final2.log" "$PWD/bench/final2-failed.sh"
fi
H=$HOME/llm-work/heldout
[ "$(cat /sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw)" = 15000000 ] || { echo "limit is not 15 W"; exit 1; }
for t in 0 1; do for m in qwen36-iq4 lfm25; do
  bench/serve.py bench/plans/final2-long-failed-$m.json --rounds 1 --first $t --asks prose --warmup --fixed --idle 20 --rotate "$H/prose-long.txt,$H/code-long.txt" --out final2-long-failed-$m
done; MSG="Variants that failed before, with the new setup, text $((t+1)) of 2" dev/autosave.sh | head -1; done
