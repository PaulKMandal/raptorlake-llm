#!/bin/bash
# go2.sh [ROUND 0-5]: starts or continues the shorter final tests as the service llm-final. Runs that have a result are not repeated.
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "already running"; exit 1; }
bench/power.py 2 | grep -q chip || { echo 'No power data. After a restart run:  sudo chown "$USER" /sys/class/powercap/intel-rapl:*/energy_uj'; exit 1; }
[ ! -e "$HOME/llm-work/PAUSE" ] || unlink "$HOME/llm-work/PAUSE"
systemd-run --user --unit llm-final --collect --property=StandardOutput=append:"$PWD/results/final2.log" --property=StandardError=append:"$PWD/results/final2.log" "$PWD/bench/final2-rounds.sh" "${1:-0}" && echo "final tests running"
