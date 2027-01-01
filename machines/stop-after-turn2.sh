#!/bin/bash
# stop-after-turn2.sh: ORDERS.md 2027-01-01 02:10: old final tests only up to the end of turn 2 of 6. Once machines/final.sh logs
# "turn 2 of 6, lfm25 done", stop and disable llm-final, so that it doesn't start turn 3 nor come back at boot. Run every minute by llm-guard.
cd "$(dirname "$0")/.." || exit 1
grep -q "turn 2 of 6, lfm25 done" results/final-i7-1370p.log || exit 0
systemctl --user is-enabled -q llm-final || systemctl --user is-active -q llm-final || exit 0
systemctl --user disable --now llm-final; podman rm -f -t 5 llm-bench-server >/dev/null 2>&1
echo "$(date '+%F %H:%M') stop-after-turn2: old final tests stopped after turn 2 of 6, as ORDERS.md asks" | tee -a machines/i7-1370p-log.md
