#!/bin/bash
# pause.sh now|after|go: pauses the final tests so that the laptop is free, and lets them go on.
#   after  finishes the current run first (up to 30 minutes on a slow setup), nothing is lost
#   now    drops the current run at once; it is repeated later. Frees about 20 GB of memory
#   go     goes on. After a restart of the laptop use bench/go2.sh instead
F=$HOME/llm-work/PAUSE
case $1 in
  after) touch "$F"; echo "pauses after the current run";;
  now) touch "$F"; systemctl --user stop llm-final llm-queue 2>/dev/null; podman rm -f llm-bench-server >/dev/null 2>&1; echo "stopped, go on with bench/go2.sh, then bench/queue.sh start";;
  go) [ ! -e "$F" ] || unlink "$F"; { systemctl --user is-active -q llm-final || systemctl --user is-active -q llm-queue; } && echo "goes on" || echo "not running, use bench/go2.sh";;
  *) sed -n 2,5p "$0"; exit 1;;
esac
