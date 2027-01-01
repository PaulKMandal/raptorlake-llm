#!/bin/bash
# handover.sh: read-only check that this laptop is ready for everyday use. Changes nothing; run after the last test, which ends by 06:00 on January 2.
bad=0; c(){ if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "CHECK $1: $2 (should be $3)"; bad=1; fi; }
c "power limit 15 W" "$(cat /sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw)" 15000000
for u in llm-final llm-failed-wait llm-plain-wait llm-awake llm-autosave.timer; do c "$u stopped" "$(systemctl --user is-active $u)" inactive; done
c "no test container left" "$(podman ps --format '{{.Names}}' | grep -cvE '^webui-local(-models)?$')" 0
c "no pause file left" "$([ -e ~/llm-work/PAUSE ] && echo there || echo none)" none
c "app's model server runs the old version" "$(podman inspect -f '{{.ImageName}}' webui-local-models)" localhost/webui-local-models:tuned
c "chat page answers" "$(curl -s -o /dev/null -m 10 -w '%{http_code}' http://127.0.0.1:8082/)" 200
c "graphics errors in the last hour" "$(journalctl -k --no-pager --since -1h | grep -cE 'Fence expiration|GPU HANG')" 0
cd "$(dirname "$0")/.." && git fetch -q && c "all results pushed" "$(git status --porcelain | wc -l) $(git rev-list --count origin/main..HEAD)" "0 0"
echo "memory free: $(free -g | awk '/^Mem/{print $7}') GB, disk free: $(df -h --output=avail ~ | tail -1)"; exit $bad
