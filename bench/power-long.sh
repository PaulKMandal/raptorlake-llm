#!/bin/bash
# power-long.sh [PAIRS]: our new setup (:final2) at 15 and 20 W in turn (order alternates), LONG tuning text, both models. Frozen list, experiment 3.
# Restores 15 W at the end, on errors, when stopped, and when the chip passes 95 C. Clock, throttling, limit and temperature: results/31-power-long-clock.csv
cd "$(dirname "$0")/.." || exit 1
L=/sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw; G=/sys/class/drm/card1/gt/gt0; C=results/31-power-long-clock.csv; B=15000000
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
[ "$(cat $L)" = $B ] && [ -w $L ] || { echo "limit is not 15 W or not writable"; exit 1; }
for z in /sys/class/thermal/thermal_zone*; do [ "$(cat "$z/type")" = x86_pkg_temp ] && T=$z/temp; done; [ -r "$T" ] || { echo "no temperature"; exit 1; }
back(){ echo $B > $L; [ -z "$W" ] || kill "$W" 2>/dev/null; echo "$(date) limit is $(cat $L)"; }
trap back EXIT; trap 'exit 1' INT TERM HUP
echo time,limit_uw,mhz,throttled,pl1,pl2,thermal,temp > $C
( while sleep 0.5; do t=$(cat "$T"); echo "$(date +%s.%N | cut -c1-14),$(cat $L $G/rps_act_freq_mhz $G/throttle_reason_{status,pl1,pl2,thermal} | paste -sd,),$t" >> $C
    [ "$t" -lt 95000 ] || { echo $B > $L; echo "TOO HOT: $t, back to 15 W"; kill -TERM $$; exit; }; done ) & W=$!
for m in qwen36-iq4 lfm25; do python3 -c 'import json,sys; json.dump({"Full":json.load(open(sys.argv[1]))["Full"]},open(sys.argv[2],"w"))' bench/plans/final2-long-$m.json bench/plans/31-power-long-$m.json; done
for r in $(seq 0 $((${1:-3}-1))); do for m in lfm25 qwen36-iq4; do
  [ $((r % 2)) = 0 ] && o="15 20" || o="20 15"
  for w in $o; do echo ${w}000000 > $L; echo "round $r, $m, limit $(cat $L)"
    bench/serve.py bench/plans/31-power-long-$m.json --text bench/long.txt --rounds 1 --first "$r" --asks prose --warmup --fixed --idle 20 --out "31-power-long-$m-$w" & wait $!; done
done; done
