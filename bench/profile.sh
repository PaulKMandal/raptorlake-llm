#!/bin/bash
# profile.sh LOG|- MODEL-FILE UBATCH FA [server options]: after the job writing LOG, times every graphics operation of a build
# with GGML_VK_PERF_LOGGER while it reads about 14,000 tokens. Variables: BUILD (drain), BYTES of text, PREDICT tokens, TAG for the file.
# Writes results/profile-*.txt.
cd "$(dirname "$0")/.."; W=$HOME/llm-work; log=$1 model=$2 ub=$3 fa=$4; shift 4; n=0
if [ "$log" != - ]; then until grep -q '^\[exited with code' "$log"; do sleep 5; n=$((n+5)); [ $n -lt 21600 ] || { echo "gave up waiting for $log"; exit 1; }; done; fi
name=llm-bench-profile; out=results/profile-$(basename "$model" .gguf)-ub$ub-fa$fa$TAG.txt
podman rm -f $name >/dev/null 2>&1
podman run -d --name $name --security-opt label=disable --device /dev/dri --group-add keep-groups -p 127.0.0.1:18081:8080 \
  -e GGML_VK_PERF_LOGGER=1 -e GGML_VK_DISABLE_ASYNC=1 $EXTRA -v $W:/w:ro -v $HOME/.local/share/webui-local/models:/models:ro localhost/llm-dev \
  /w/build/${BUILD:-drain}/bin/llama-server -m "/models/$model" -ngl 99 --fit on -c 32768 -b $ub -ub $ub -fa $fa "$@" --host 0.0.0.0 --port 8080 >/dev/null
for i in $(seq 1 120); do curl -fs -m 2 http://127.0.0.1:18081/health >/dev/null 2>&1 && break; sleep 1; done
since=$(date +%s)
head -c ${BYTES:-51000} $W/long.txt | python3 -c 'import json,sys; print(json.dumps({"prompt":sys.stdin.read(),"n_predict":int(sys.argv[1]),"temperature":0,"cache_prompt":False}))' "${PREDICT:-8}" |
  curl -s -m 1500 http://127.0.0.1:18081/completion -H 'Content-Type: application/json' -d @- | python3 -c 'import json,sys; t=json.load(sys.stdin)["timings"]; print("tokens",t["prompt_n"],"read",round(t["prompt_per_second"],1))'
echo "cancelled: $(journalctl -k --no-pager --since @$since | grep -c 'Fence expiration')"
podman logs $name >$out 2>&1; podman rm -f $name >/dev/null 2>&1
echo "$out: $(wc -l <$out) lines"
