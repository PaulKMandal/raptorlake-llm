#!/bin/bash
# last.sh: waits for the queue, repeats runs of the smaller models that could not load because a stopped server still held the memory
# (moved to results/small-invalid-memory.jsonl), then the quality test on the chat text.
cd "$(dirname "$0")/.." || exit 1
until grep -qx turn3-processor ~/llm-work/queue-done && ! systemctl --user is-active -q llm-queue && [ ! -e ~/llm-work/PAUSE ]; do sleep 30; done
H=$HOME/llm-work/heldout
python3 - <<'P' > /tmp/claude-1000/again.$$ || exit 1
import glob, json
for f in sorted(glob.glob("results/small-*-*.jsonl")):
    if "invalid" in f: continue
    L = open(f).readlines(); bad = [l for l in L if "initializing" in json.loads(l).get("failed", "")]
    if bad:
        open("results/small-invalid-memory.jsonl", "a").writelines(bad); open(f, "w").writelines(l for l in L if l not in bad)
        kind, m = f.split("/")[-1][6:-6].split("-", 1)
        for n in sorted({json.loads(l)["round"] for l in bad}): print(kind, m, n)
P
while read -r k m n; do echo "$(date) AGAIN $k $m round $n"
  bench/serve.py bench/plans/small-$m.json --rounds 1 --first "$n" --asks prose --warmup --fixed --idle 20 --rotate "$H/prose-$k.txt,$H/code-$k.txt,$H/chat-$k.txt" --out small-$k-$m </dev/null
done < /tmp/claude-1000/again.$$
exec bench/quality-chat.sh
