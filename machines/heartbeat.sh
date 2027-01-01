#!/bin/bash
# heartbeat.sh: installed as /usr/local/sbin/llm-heartbeat, run by llm-heartbeat.service (root), source kept in the repo.
# Every minute: write and fsync a file, put a line in the journal and read it back. Only if both work, tell systemd "alive".
# No word for 5 minutes (WatchdogSec) means disk or journal are stuck: the unit fails and FailureAction=reboot-force restarts
# the laptop; if that shutdown hangs too, the hardware watchdog (RebootWatchdogSec=3min) finishes it. Doesn't touch the graphics chip.
D=/var/lib/llm-heartbeat; mkdir -p $D
systemd-notify --ready
while :; do
  now=$(date +%s)
  echo "$now" > $D/beat.tmp && sync $D/beat.tmp && mv $D/beat.tmp $D/beat &&
  logger -t llm-heartbeat "beat $now" &&
  timeout 30 journalctl -q -t llm-heartbeat --since "@$((now - 5))" -o cat | grep -q "beat $now" &&
  systemd-notify WATCHDOG=1
  sleep 60
done
