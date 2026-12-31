#!/bin/bash
# stage11.sh LOG: waits for the benchmark that writes LOG, builds the app's model server from the raptorlake-tuning branch as
# localhost/webui-local-models:tuned (the live image is not touched), and asks both models a short and a long question through it.
cd "$(dirname "$0")/.." || exit 1
n=0; until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 5400 ] || { echo "the benchmark did not end"; exit 1; }; done
podman build -q -t localhost/webui-local-models:tuned -f server/Containerfile "$HOME/llm-work/webui-local" >"$HOME/llm-work/build/image-tuned.log" 2>&1 || { echo "BUILD FAILED"; tail -15 "$HOME/llm-work/build/image-tuned.log" | cut -c1-300; exit 1; }
echo "image built"; N=llm-app-test; podman rm -f $N >/dev/null 2>&1; trap 'podman rm -f -t 5 $N >/dev/null 2>&1' EXIT
podman run -d --name $N --security-opt label=disable --device /dev/dri --group-add keep-groups -p 127.0.0.1:19293:9293 -v "$HOME/.local/share/webui-local/models:/models:ro" localhost/webui-local-models:tuned >/dev/null
sleep 5; podman logs $N 2>&1 | head -3 | cut -c1-200
since=$(date +%s)
for m in qwen36-iq4 lfm25; do for t in bench/text.txt "$HOME/llm-work/long.txt"; do
  python3 -c 'import json,sys; print(json.dumps({"model":sys.argv[1],"messages":[{"role":"user","content":open(sys.argv[2]).read()+"\n\nExplain in plain words what the text above is about."}],"temperature":0,"max_tokens":128}))' $m "$t" |
  curl -s -m 1500 http://127.0.0.1:19293/v1/chat/completions -H 'Content-Type: application/json' -d @- |
  python3 -c 'import json,sys; d=json.load(sys.stdin); t=d["timings"]; m=d["choices"][0]["message"]; print(sys.argv[1],t["prompt_n"],"tokens: read",round(t["prompt_per_second"],1),"write",round(t["predicted_per_second"],2),repr(((m.get("reasoning_content") or "")+(m.get("content") or ""))[:140]),flush=True)' $m
done; done
echo "cancelled: $(journalctl -k --no-pager --since @$since | grep -c 'Fence expiration')"
