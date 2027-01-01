#!/bin/bash
# power-sweep-i7.sh [REPEATS]: speed against power limit on the i7 (owner, 2027-01-01: "a graph of power vs tok/s ... 5, 10, 15 to 30 (or max)").
# Our setup (Full, :final2), both models, long tuning text (reading and writing speed from one run). Power mode stays Balanced; only the long-term
# limit (intel-rapl-mmio:0 PL1) is set, as on the first laptop. Levels: 5 10 14 15 20 25 30 W, then 35 and 40 W if the value is accepted
# (above what Lenovo's modes use, "or max"). Each repeat goes through the levels in a new random order (seeded), so drift can't pass for power.
# Before every run, the limit is set again and checked. The clock CSV records the real limit twice a second, so a run with a limit change is seen.
# Always back to 14 W: at the end, on errors, when stopped, and when the chip passes 95 C. Results: results/33-power-sweep-MODEL-WATTS-i7-1370p.jsonl
cd "$(dirname "$0")/.." || exit 1
S=i7-1370p; L=/sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw; G=/sys/class/drm/card1/gt/gt0; C=results/33-power-sweep-clock-$S.csv
B=14000000; LEVELS="5 10 14 15 20 25 30 35 40"; R=${1:-3}
[ "$(cat $L)" = $B ] && [ "$(cat /sys/firmware/acpi/platform_profile)" = balanced ] || { echo "not Balanced at 14 W"; exit 1; }
for z in /sys/class/thermal/thermal_zone*; do [ "$(cat "$z/type")" = x86_pkg_temp ] && T=$z/temp; done; [ -r "$T" ] || { echo "no temperature"; exit 1; }
set_w(){ echo "$1" | sudo tee $L >/dev/null; sleep 1; [ "$(cat $L)" = "$1" ]; }
back(){ set_w $B; [ -z "$W" ] || kill "$W" 2>/dev/null; echo "$(date) limit back to $(cat $L)"; }
trap back EXIT; trap 'exit 1' INT TERM HUP
[ -s $C ] || echo time,limit_uw,mhz,throttled,pl1,pl2,thermal,temp > $C
( while sleep 0.5; do t=$(cat "$T"); echo "$(date +%s.%N | cut -c1-14),$(cat $L $G/rps_act_freq_mhz $G/throttle_reason_{status,pl1,pl2,thermal} | paste -sd,),$t" >> $C
    [ "$t" -lt 95000 ] || { echo $B | sudo tee $L >/dev/null; echo "TOO HOT: $t, back to 14 W"; kill -TERM $$; exit; }; done ) & W=$!
ok=""; for w in $LEVELS; do if set_w ${w}000000; then ok="$ok $w"; else echo "limit $w W not accepted (reads $(cat $L)), left out"; fi; done; set_w $B
echo "$(date) levels:$ok"
for m in qwen36-iq4 lfm25; do python3 -c 'import json,sys; json.dump({"Full":json.load(open(sys.argv[1]))["Full"]},open(sys.argv[2],"w"))' bench/plans/final2-long-$m-$S.json bench/plans/33-power-sweep-$m-$S.json; done
for r in $(seq 0 $((R-1))); do
  order=$(python3 -c 'import random,sys; l=sys.argv[2].split(); random.Random(int(sys.argv[1])).shuffle(l); print(*l)' $((1000+r)) "$ok")
  for w in $order; do for m in lfm25 qwen36-iq4; do
    set_w ${w}000000 || { echo "limit $w W didn't hold; stopped"; exit 1; }
    echo "repeat $r, $m, limit $(cat $L)"
    bench/serve.py bench/plans/33-power-sweep-$m-$S.json --text bench/long.txt --rounds 1 --first "$r" --asks prose --warmup --fixed --idle 20 --out "33-power-sweep-$m-$w-$S" & wait $!
    [ "$(cat $L)" = ${w}000000 ] || echo "WARNING: limit changed during the run to $(cat $L)"
  done; done
done
