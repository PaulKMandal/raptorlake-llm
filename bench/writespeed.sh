#!/bin/bash
# writespeed.sh MODEL-FILE UBATCH FA RUNS BYTES PREDICT OUT [server options]: normal writing speed, without the profiler.
# REQ: extra JSON for the request, for example {"ignore_eos":true}. Same server settings as bench/profile.sh, minus GGML_VK_PERF_LOGGER and GGML_VK_DISABLE_ASYNC. BUILD (app), EXTRA as in profile.sh.
cd "$(dirname "$0")/.."; W=$HOME/llm-work; model=$1 ub=$2 fa=$3 runs=$4 bytes=$5 predict=$6 out=$7; shift 7
name=llm-bench-profile; podman rm -f $name >/dev/null 2>&1
podman run -d --name $name --security-opt label=disable --device /dev/dri --group-add keep-groups -p 127.0.0.1:18081:8080 \
  $EXTRA -v $W:/w:ro -v $HOME/.local/share/webui-local/models:/models:ro localhost/llm-dev \
  /w/build/${BUILD:-app}/bin/llama-server -m "/models/$model" -ngl 99 --fit on -c 32768 -b $ub -ub $ub -fa $fa "$@" --host 0.0.0.0 --port 8080 >/dev/null
for i in $(seq 1 180); do curl -fs -m 2 http://127.0.0.1:18081/health >/dev/null 2>&1 && break; sleep 1; done
since=$(date +%s)
for r in $(seq 1 $runs); do sleep 20; bench/writespeed.py http://127.0.0.1:18081 $W/long.txt $bytes $predict $out ${REQ:-\{\}}; done
echo "cancelled: $(journalctl -k --no-pager --since @$since | grep -c 'Fence expiration')"
podman logs $name > "${out%.jsonl}.log" 2>&1; podman rm -f $name >/dev/null 2>&1
