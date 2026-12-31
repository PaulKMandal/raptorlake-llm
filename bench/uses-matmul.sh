#!/bin/bash
# uses-matmul.sh: sends llama-server a prompt of about 1,700 tokens and fails if flash attention did not take the matmul path.
N=llm-bench-quick; podman rm -f $N >/dev/null 2>&1; trap 'podman rm -f -t 1 $N >/dev/null 2>&1' EXIT
podman run -d --name $N --security-opt label=disable --device /dev/dri --group-add keep-groups -p 127.0.0.1:18082:8080 -e GGML_VK_DISABLE_ASYNC=1 -e GGML_VK_DRAIN_SUBMITS=1 -e GGML_VK_FA_MATMUL_LOG=1 \
  -v $HOME/llm-work:/w:ro -v $HOME/.local/share/webui-local/models:/models:ro localhost/llm-dev /w/build/drain/bin/llama-server -m /models/qwen3.6-iq4/Qwen3.6-35B-A3B-UD-IQ4_XS.gguf \
  -ngl 99 --fit on -c 32768 -b 2048 -ub 2048 -fa on --host 0.0.0.0 --port 8080 >/dev/null
for i in $(seq 1 90); do curl -fs -m 2 http://127.0.0.1:18082/health >/dev/null 2>&1 && break; sleep 1; done
read=$(head -c 7000 $HOME/llm-work/long.txt | python3 -c 'import json,sys; print(json.dumps({"prompt":sys.stdin.read(),"n_predict":24,"temperature":0,"cache_prompt":False}))' |
  curl -s -m 90 http://127.0.0.1:18082/completion -H 'Content-Type: application/json' -d @- | python3 -c 'import json,sys; d=json.load(sys.stdin); t=d["timings"]; print(t["prompt_n"],"tokens, reads",round(t["prompt_per_second"],1),"| says",repr(d["content"][:80]))')
skipped=$(podman logs $N 2>&1 | grep -c 'without matmul'); echo "server check: $read | skipped $skipped times"
podman logs $N 2>&1 | grep 'without matmul' | tail -1 | cut -c1-500
[ -n "$read" ] && [ "$skipped" = 0 ]
