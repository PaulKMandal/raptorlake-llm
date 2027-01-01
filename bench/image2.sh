#!/bin/bash
# image2.sh: app image with the writing fixes (:final2, and :final2-oldmesa with the original Mesa), then one short question to each model through the whole app server
cd "$(dirname "$0")/.." || exit 1
systemctl --user is-active -q llm-final && { echo "the final tests are running"; exit 1; }
I=localhost/webui-local-models; L=~/llm-work/build/image-final2.log
podman build -q -t $I:final2 -f server/Containerfile ~/llm-work/webui-local >$L 2>&1 || { echo "BUILD FAILED"; tail -15 $L | cut -c1-300; exit 1; }
printf "FROM $I:original\nCOPY --from=$I:final2 /opt/llama /opt/llama\n" | podman build -q -t $I:final2-oldmesa - >>$L 2>&1 || { echo "OLD MESA IMAGE FAILED"; exit 1; }
for t in final final2; do echo "$t: $(podman run --rm --entrypoint sh $I:$t -c "dpkg-query -W -f '\${Version}' mesa-vulkan-drivers")"; done
N=llm-app-test; podman rm -f $N >/dev/null 2>&1; trap 'podman rm -f -t 5 $N >/dev/null 2>&1' EXIT; since=$(date +%s)
podman run -d --name $N --security-opt label=disable --device /dev/dri --group-add keep-groups -p 127.0.0.1:19293:9293 -v "$HOME/.local/share/webui-local/models:/models:ro" $I:final2 >/dev/null; sleep 5
for m in qwen36-iq4 lfm25; do python3 -c 'import json,sys; print(json.dumps({"model":sys.argv[1],"messages":[{"role":"user","content":open("bench/text.txt").read()+"\n\nExplain in plain words what the text above is about."}],"temperature":0,"max_tokens":128}))' $m |
  curl -s -m 600 http://127.0.0.1:19293/v1/chat/completions -H 'Content-Type: application/json' -d @- |
  python3 -c 'import json,sys; d=json.load(sys.stdin); t=d["timings"]; m=d["choices"][0]["message"]; print(sys.argv[1],t["prompt_n"],"tokens: read",round(t["prompt_per_second"],1),"write",round(t["predicted_per_second"],2),repr(((m.get("reasoning_content") or "")+(m.get("content") or ""))[:160]),flush=True)' $m; done
echo "cancelled: $(journalctl -k --no-pager --since @$since | grep -c 'Fence expiration')"
