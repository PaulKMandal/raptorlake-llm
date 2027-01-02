#!/bin/bash
# queue.sh [start]: experiments 3 to 6 of the frozen list (ABLATION.md), one after the other, once all 229 runs of 1 and 2 exist.
# start: as the service llm-queue. Finished steps are remembered in ~/llm-work/queue-done and not repeated. bench/pause.sh pauses it too.
cd "$(dirname "$0")/.." || exit 1
if [ "$1" = start ]; then
  systemctl --user is-active -q llm-queue && { echo "queue already waiting"; exit 0; }
  exec systemd-run --user --unit llm-queue --collect --property=StandardOutput=append:"$PWD/results/queue.log" --property=StandardError=append:"$PWD/results/queue.log" "$PWD/bench/queue.sh"
fi
D=$HOME/llm-work/queue-done; touch "$D"; P=$HOME/llm-work/PAUSE
free(){ while [ -e "$P" ] || systemctl --user is-active -q llm-final; do sleep 20; done; }
until [ "$(bench/check2.py | tail -1)" = "229 of 229 runs" ]; do sleep 60; done
step(){ n=$1; shift; grep -qx "$n" "$D" && return 0; free; echo "$(date) START $n"; if "$@"; then echo "$n" >>"$D"; echo "$(date) DONE $n"; else echo "$(date) PROBLEM $n, exit code $?"; return 1; fi; }
quality(){ bench/small-get.sh & bench/quality-heldout.sh; r=$?; wait; return $r; }
ready(){ bench/small-get.sh | tee /dev/stderr | grep -qx "all three ready"; }
# experiment 3 (bench/power-long.sh) is postponed: the 20 W limit has no effect at present, see JOURNAL.md, 2027-01-01 19:45
[ "$(cat /sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw)" = 15000000 ] || { echo "LIMIT IS NOT 15 W, queue stops"; exit 1; }
step quality quality
step models ready && step small bench/small.sh
step turn3-graphics bench/final2-turn3.sh graphics
step turn3-processor bench/final2-turn3.sh processor
MSG="Frozen list finished" dev/autosave.sh | head -1; echo "$(date) END OF QUEUE: $(paste -sd' ' "$D")"
