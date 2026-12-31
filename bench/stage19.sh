#!/bin/bash
# stage19.sh: builds src-app and the app image with the rule for small heads, checks all f16 attention cases, repeats lfm25 with and without the fix
cd "$(dirname "$0")/.." || exit 1
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w"
$D localhost/llm-dev bash -c 'cmake --build /w/build/app -j 8 --target test-backend-ops llama-server >/w/build/app.log 2>&1' || { grep error: "$HOME/llm-work/build/app.log" | head; exit 1; }
podman build -q -t localhost/webui-local-models:tuned -f server/Containerfile "$HOME/llm-work/webui-local" >"$HOME/llm-work/build/image-tuned.log" 2>&1 || { echo "IMAGE FAILED"; exit 1; }
printf 'FROM localhost/webui-local-models:original\nCOPY --from=localhost/webui-local-models:tuned /opt/llama /opt/llama\n' | podman build -q -t localhost/webui-local-models:tuned-oldmesa - >/dev/null
echo "built"; since=$(date +%s)
$D -e GGML_VK_DISABLE_ASYNC=1 -e GGML_VK_MAX_IN_FLIGHT=2 localhost/llm-dev /w/build/app/bin/test-backend-ops test -b Vulkan0 -o FLASH_ATTN_EXT -p f16 >results/app-tests.txt 2>&1; code=$?
grep -E 'FAIL|tests passed' results/app-tests.txt | cut -c1-250 | tail -5; echo "test exit $code, cancelled $(journalctl -k --no-pager --since @$since | grep -c 'Fence expiration')"; [ $code = 0 ] || exit 1
bench/serve.py bench/plans/20-heads-lfm25.json --rounds 3 --asks prose --warmup --fixed --idle 20 --out 21-heads-lfm25
bench/serve.py bench/plans/20-heads-lfm25.json --rounds 1 --asks prose --warmup --fixed --idle 20 --text "$HOME/llm-work/long.txt" --out 21-heads-long-lfm25
bench/show.py 21-heads-lfm25 21-heads-long-lfm25; dev/autosave.sh | head -1
