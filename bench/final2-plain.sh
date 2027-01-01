#!/bin/bash
# final2-plain.sh: plain llama.cpp on graphics with its default settings, in the same image as our setup (:mesa26; only libggml-vulkan.so differs from :final2).
# Three short and three long texts, both models. "wait": starts itself as service llm-final once bench/final2-failed.sh is complete.
cd "$(dirname "$0")/.." || exit 1
if [ "$1" = wait ]; then
  ready(){ python3 -c '
import json
for m in ("qwen36-iq4", "lfm25"):
    names = set(json.load(open(f"bench/plans/final2-long-failed-{m}.json")))
    have = {(r["round"], r["name"]) for r in map(json.loads, open(f"results/final2-long-failed-{m}.jsonl"))}
    assert all((n, x) in have for n in (0, 1) for x in names)' 2>/dev/null; }
  until ready && ! systemctl --user is-active -q llm-final; do sleep 30; done
  exec systemd-run --user --unit llm-final --collect --property=StandardOutput=append:"$PWD/results/final2.log" --property=StandardError=append:"$PWD/results/final2.log" "$PWD/bench/final2-plain.sh"
fi
H=$HOME/llm-work/heldout
[ "$(cat /sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw)" = 15000000 ] || { echo "limit is not 15 W"; exit 1; }
for m in qwen36-iq4 lfm25; do for k in short long; do
  bench/serve.py bench/plans/final2-plain-$m.json --rounds 3 --asks prose --warmup --fixed --idle 20 --rotate "$H/prose-$k.txt,$H/code-$k.txt,$H/chat-$k.txt" --out final2-plain-$k-$m
done; MSG="Plain llama.cpp in the same image as our setup, $m" dev/autosave.sh | head -1; done
