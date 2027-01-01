#!/bin/bash
# final2-turn3.sh graphics|processor: rounds out old turn 3 for plain and newest llama.cpp (D, E) in the old container (Mesa 26.3.3), so that turns 1 to 3
# hold two runs of each short text and one of each long text. Long: the frozen chat runs, labelled round 3 (index 2), results/final2-long-box-*.
# Short: code and chat (old round index 4 and 5), results/final2-turn3-short-*. Left out: newest llama.cpp with qwen36-iq4
# on graphics on the long text (garbage on both others); the pinned version runs there. Processor: only the pinned version, the newest runs on the i7.
cd "$(dirname "$0")/.." || exit 1
case $1 in graphics|processor) ;; *) echo "graphics or processor"; exit 1;; esac
systemctl --user is-active -q llm-final && { echo "other tests are running"; exit 1; }
[ "$(cat /sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw)" = 15000000 ] || { echo "limit is not 15 W"; exit 1; }
bench/final2-late.sh check || exit 1
python3 - "$1" <<'P' || exit 1
import json, sys
w = sys.argv[1]
for m in ("qwen36-iq4", "lfm25"):
    old, late = (json.load(open(f"bench/plans/{f}-{m}.json")) for f in ("final", "final2-long-box-late"))
    pick = lambda p: {k: v for k, v in p.items() if k[:2] in (("D ", "E ") if w == "graphics" else ("D ",)) and k.endswith(w)}
    assert all(old[k] == v for k, v in late.items())  # the same setups as in turns 1 and 2
    for k, p in (("short", pick(old)), ("long", pick(late) or {k: old[k] for k in ("D llama.cpp, graphics",)})): json.dump(p, open(f"bench/plans/final2-turn3-{k}-{w}-{m}.json", "w"), indent=1); print(m, k, list(p))
P
[ "$2" != plans ] || exit 0
H=$HOME/llm-work/heldout; S="--asks prose --warmup --fixed --idle 20"
for m in qwen36-iq4 lfm25; do
  bench/serve.py bench/plans/final2-turn3-short-$1-$m.json --first 4 --rounds 2 $S --rotate "$H/prose-short.txt,$H/code-short.txt,$H/chat-short.txt" --out final2-turn3-short-$m
  bench/serve.py bench/plans/final2-turn3-long-$1-$m.json --first 2 --rounds 1 $S --rotate "$H/prose-long.txt,$H/code-long.txt,$H/chat-long.txt" --out final2-long-box-$m
done; MSG="Old turn 3 rounded out for plain and newest llama.cpp, $1" dev/autosave.sh | head -1
