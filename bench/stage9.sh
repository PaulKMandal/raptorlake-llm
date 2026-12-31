#!/bin/bash
# stage9.sh LOG: waits for the benchmark that writes LOG, builds src-app, checks flash attention, times 8 to 16 queries,
# then tests how much waiting is safe on 24,000 tokens. Stops at the first wrong answer.
cd "$(dirname "$0")/.." || exit 1
n=0; until grep -q '^\[exited with code' "$1"; do sleep 5; n=$((n+5)); [ $n -lt 5400 ] || { echo "the benchmark did not end"; exit 1; }; done
D="podman run --rm --security-opt label=disable --device /dev/dri --group-add keep-groups -v $HOME/llm-work:/w"
$D localhost/llm-dev bash -c 'cmake -S /w/src-app -B /w/build/app -G Ninja -DCMAKE_BUILD_TYPE=Release -DGGML_VULKAN=ON >/w/build/app.log 2>&1 &&
  cmake --build /w/build/app -j 8 --target test-backend-ops llama-server llama-bench >>/w/build/app.log 2>&1' || { echo "BUILD FAILED"; grep -E 'error' ~/llm-work/build/app.log | head; exit 1; }
echo built
since=$(date +%s)
timeout 1500 $D -e GGML_VK_DISABLE_ASYNC=1 -e GGML_VK_DRAIN_SUBMITS=8 localhost/llm-dev /w/build/app/bin/test-backend-ops test -b Vulkan0 -o FLASH_ATTN_EXT -p 'f16' >results/app-tests.txt 2>&1; code=$?
grep -E 'FAIL|tests passed' results/app-tests.txt | cut -c1-250 | tail -8
echo "test exit $code, cancelled: $(journalctl -k --no-pager --since @$since | grep -c 'Fence expiration')"
[ $code = 0 ] || { echo "CHECKS FAILED, long prompts not started"; exit 1; }
for e in 1 100000; do echo "== new code from $e queries"
  timeout 120 $D -e GGML_VK_FA_MATMUL_MIN=$e localhost/llm-dev /w/build/app/bin/test-backend-ops perf -b Vulkan0 -o FLASH_ATTN_EXT -p 'n_cells=32768,kv=(2048|24576),nb=(8|9|12|16),' 2>&1 | grep -oE 'kv=[0-9]+,nb=[0-9]+|[0-9.]+ us/run' | paste - -
done | tee results/switchover-9.txt
for m in qwen36-iq4 lfm25; do bench/serve.py bench/plans/16-waits-long-$m.json --rounds 1 --asks prose --text "$HOME/llm-work/long.txt"; done
dev/autosave.sh | head -1
