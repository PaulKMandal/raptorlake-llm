#!/bin/bash
# stop-after-turn2.sh: ORDERS.md 2027-01-01 02:10 and 04:05: old final tests only up to the end of turn 2 of 6. Once machines/final.sh logs
# "turn 2 of 6, lfm25 done", stop and disable llm-final (then still running final.sh) ONCE, so turn 3 doesn't start and it doesn't come
# back at boot. Leaves a marker, because llm-final is later reused for machines/final2-rounds.sh. Run every minute by llm-guard.
cd "$(dirname "$0")/.." || exit 1
M=$HOME/llm-work/stopped-after-turn2
[ -e "$M" ] && exit 0
grep -q "turn 2 of 6, lfm25 done" results/final-i7-1370p.log || exit 0
grep -q "machines/run.sh" ~/.config/systemd/user/llm-final.service || { touch "$M"; exit 0; }  # already switched by hand
systemctl --user disable --now llm-final; podman rm -f -t 5 llm-bench-server >/dev/null 2>&1; touch "$M"
echo "- $(date '+%F %H:%M') stop-after-turn2: old final tests stopped after turn 2 of 6, as ORDERS.md asks" >> machines/i7-1370p-log.md
