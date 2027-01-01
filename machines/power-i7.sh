#!/bin/bash
# power-i7.sh [PAIRS]: the i7 counterpart of bench/power-long.sh (first laptop's experiment 3), approved by the owner on 2027-01-01:
# our setup (Full, :final2) in power mode Balanced (14 W) and Performance (30 W) in turn (order alternates), long tuning text, both models.
# It switches the power mode as GNOME does (the PowerProfiles D-Bus service, here tuned-ppd; powerprofilesctl isn't installed). That also changes the processor's energy preference, not only the limit.
# Always back to Balanced: at the end, on errors, when stopped, and when the chip passes 95 C. Clock etc.: results/31-power-long-clock-i7-1370p.csv
cd "$(dirname "$0")/.." || exit 1
PP="net.hadess.PowerProfiles /net/hadess/PowerProfiles net.hadess.PowerProfiles ActiveProfile"
mode(){ if [ -n "$1" ]; then busctl set-property $PP s "$1"; else busctl get-property $PP | cut -d\" -f2; fi; }
S=i7-1370p; L=/sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw; G=/sys/class/drm/card1/gt/gt0; C=results/31-power-long-clock-$S.csv
[ "$(cat $L)" = 14000000 ] && [ "$(mode)" = balanced ] || { echo "not Balanced at 14 W"; exit 1; }
for z in /sys/class/thermal/thermal_zone*; do [ "$(cat "$z/type")" = x86_pkg_temp ] && T=$z/temp; done; [ -r "$T" ] || { echo "no temperature"; exit 1; }
back(){ mode balanced; sleep 2; [ -z "$W" ] || kill "$W" 2>/dev/null; echo "$(date) power mode $(mode), limit $(cat $L)"; }
trap back EXIT; trap 'exit 1' INT TERM HUP
[ -s $C ] || echo time,limit_uw,mhz,throttled,pl1,pl2,thermal,temp,profile > $C
( while sleep 0.5; do t=$(cat "$T"); echo "$(date +%s.%N | cut -c1-14),$(cat $L $G/rps_act_freq_mhz $G/throttle_reason_{status,pl1,pl2,thermal} | paste -sd,),$t,$(cat /sys/firmware/acpi/platform_profile)" >> $C
    [ "$t" -lt 95000 ] || { mode balanced; echo "TOO HOT: $t, back to Balanced"; kill -TERM $$; exit; }; done ) & W=$!
for m in qwen36-iq4 lfm25; do python3 -c 'import json,sys; json.dump({"Full":json.load(open(sys.argv[1]))["Full"]},open(sys.argv[2],"w"))' bench/plans/final2-long-$m-$S.json bench/plans/31-power-long-$m-$S.json; done
for r in $(seq 0 $((${1:-3}-1))); do for m in lfm25 qwen36-iq4; do
  [ $((r % 2)) = 0 ] && o="balanced performance" || o="performance balanced"
  for p in $o; do mode $p; sleep 3; w=$(( $(cat $L) / 1000000 ))
    [ "$p" = balanced ] && [ $w = 14 ] || [ "$p" = performance ] && [ $w = 30 ] || { echo "limit $w W in $p, expected 14 or 30; stopped"; exit 1; }
    echo "round $r, $m, $p, limit $w W"
    bench/serve.py bench/plans/31-power-long-$m-$S.json --text bench/long.txt --rounds 1 --first "$r" --asks prose --warmup --fixed --idle 20 --out "31-power-long-$m-$w-$S" & wait $!; done
done; done
