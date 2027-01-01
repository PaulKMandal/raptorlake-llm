#!/bin/bash
# hang-guard.sh [start]: protects the laptop. Stops the test server once the driver has cancelled graphics work 3 times in one run ("Fence expiration"),
# or on a graphics hang: such a run is invalid anyway, and going on has hung both laptops and once frozen the i7. serve.py then records the run as failed.
# Only reads the kernel log as it grows; costs nothing while all is well. Log: results/hang-guard.log
cd "$(dirname "$0")/.." || exit 1
if [ "$1" = start ]; then exec systemd-run --user --unit llm-guard --collect --property=Restart=on-failure --property=StandardOutput=append:"$PWD/results/hang-guard.log" "$PWD/bench/hang-guard.sh"; fi
GUARD_NAME=${GUARD_NAME:-llm-bench-server}; last= n=0
while read -r line; do case $line in *"Fence expiration"*|*"GPU HANG"*) ;; *) continue;; esac
  id=$(podman inspect -f '{{.Id}}' $GUARD_NAME 2>/dev/null) || continue
  [ "$id" = "$last" ] || { last=$id; n=0; }; n=$((n+1)); [[ $line != *"GPU HANG"* ]] || n=3
  if [ $n = 3 ]; then echo "$(date) stopped $(podman inspect -f '{{.ImageName}} {{join .Config.Cmd " "}}' "$id"): $line"; podman kill "$id" >/dev/null; fi
done < <(if [ -n "$GUARD_TEST" ]; then cat "$GUARD_TEST"; else exec journalctl -kf -n 0 --no-pager; fi)
