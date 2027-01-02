#!/bin/bash
# after-rounds-i7.sh: everything after machines/final2-rounds.sh on the i7 (machines/i7-plan.md, step 5). Runs that have a result are not
# repeated (serve.py), so it can be restarted at any point. Output in results/final2-i7-1370p.log.
cd "$(dirname "$0")/.." || exit 1
S=i7-1370p; H=$HOME/llm-work/heldout; O="--asks prose --warmup --fixed --idle 20"
SH="$H/prose-short.txt,$H/code-short.txt,$H/chat-short.txt"; LO="$H/prose-long.txt,$H/code-long.txt,$H/chat-long.txt"
bench/power.py 2 | grep -q chip || { echo "NO POWER DATA, not started."; exit 1; }
exec >>"results/final2-$S.log" 2>&1
sv(){ bench/serve.py "bench/plans/$1.json" $O "${@:2}"; }
# 1. long failed variants, rounds 2 to 5 (final2-rounds.sh did 0 and 1)
for t in 2 3 4 5; do for m in qwen36-iq4 lfm25; do sv final2-long-failed-$m-$S --rounds 1 --first $t --rotate "$LO" --out final2-long-failed-$m-$S; done; done
echo "$(date) i7: failed variants, rounds 3 to 6, done"
# 2. old turn 3 for D and E (ORDERS.md 04:20): short code and chat; long chat without qwen36-iq4 graphics
for m in qwen36-iq4 lfm25; do
  sv final2-turn3-short-$m-$S --rounds 2 --first 4 --rotate "$SH" --out final2-turn3-short-$m-$S
  sv final2-long-box-late-$m-$S --rounds 1 --first 2 --rotate "$LO" --out final2-long-box-$m-$S
done; echo "$(date) i7: old turn 3 for D and E done (without qwen36-iq4 graphics, long)"
# 2b. heavy preparation while nothing is timed: smaller models, quality test, official model files (machines/prep-i7.sh, once per part)
machines/prep-i7.sh; machines/push-results.sh
# 3. smaller models (first laptop's experiment 5), once their files are in place
for m in minicpm5-15b qwen35-9b gemma4-e4b; do
  f=$(python3 -c 'import json,sys; p=json.load(open(sys.argv[1])); print(next(iter(p.values()))["args"][1])' bench/plans/small-$m.json 2>/dev/null)
  [ -n "$f" ] && [ -f "$HOME/.local/share/webui-local/models/${f#/models/}" ] || { echo "i7: $m skipped, model file missing"; continue; }
  for k in short long; do L=$SH; [ $k = long ] && L=$LO; sv small-$m --rounds 3 --rotate "$L" --out small-$k-$m-$S; done
done
# 4. official model files, once the owner has agreed the setups and plans exist (bench/plans/official-rN-{short,long}-MODEL-i7-1370p.json)
for t in 0 1 2 3 4 5; do for m in qwen36-iq4 lfm25; do for k in short long; do
  [ -f bench/plans/official-r$t-$k-$m-$S.json ] || continue; L=$SH; [ $k = long ] && L=$LO
  sv official-r$t-$k-$m-$S --rounds 1 --first $t --rotate "$L" --out official-$k-$m-$S
done; done; done
# 4b. power: 14 W (Balanced) against 30 W (Performance), approved by the owner; back to Balanced afterwards
[ -e ~/llm-work/power-done ] || { machines/power-i7.sh && touch ~/llm-work/power-done; }
# 4c. speed against power limit, 5 to 30 W (and 35, 40 W if accepted), owner's request; back to 14 W afterwards
[ -e ~/llm-work/sweep-done ] || { machines/power-sweep-i7.sh 3 && touch ~/llm-work/sweep-done; }
# 5. last of all, everything pushed first: qwen36-iq4 graphics on long texts, the runs that hung this laptop. A second freeze or "device lost" is the result.
#    Waits for step 4: runs only once official plans exist (and step 4 has run) or ~/llm-work/skip-official says to go on without them.
ls bench/plans/official-r*-$S.json >/dev/null 2>&1 || [ -e ~/llm-work/skip-official ] || { echo "$(date) i7: waiting for the official-file plans (owner) before the last block"; exit 0; }
machines/push-results.sh
sv final2-hang-qwen36-iq4-$S --rounds 6 --first 0 --rotate "$LO" --out final2-long-qwen36-iq4-$S
sv final2-long-box-hang-qwen36-iq4-$S --rounds 1 --first 2 --rotate "$LO" --out final2-long-box-qwen36-iq4-$S
[ -f bench/plans/official-hang-qwen36-iq4-$S.json ] && sv official-hang-qwen36-iq4-$S --rounds 6 --first 0 --rotate "$LO" --out official-long-qwen36-iq4-$S
echo "$(date) i7: all done"
